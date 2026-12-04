// Vercel Serverless API for Findy (PostgreSQL-backed with Upstash/Memory fallback)
const crypto = require('crypto');

let Pool = null;
try {
  ({ Pool } = require('pg'));
} catch (_) {
  Pool = null;
}

const MAX_ITEMS = 200;
const MAX_CLAIMS = 200;
const MAX_CHATS_PER_ROOM = 120;
const SESSION_TTL_MS = 7 * 24 * 60 * 60 * 1000;

const PG_URL =
  process.env.POSTGRES_URL ||
  process.env.DATABASE_URL ||
  process.env.POSTGRES_PRISMA_URL ||
  '';

const SESSION_SECRET =
  process.env.SESSION_SECRET ||
  crypto
    .createHash('sha256')
    .update(PG_URL || 'findy-session-secret-v1')
    .digest('hex');

function hashPassword(raw) {
  const str = (raw || '').toString();
  if (!str) return '';
  if (str.startsWith('scrypt$')) return str;
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(str, salt, 32).toString('hex');
  return `scrypt$${salt}$${derived}`;
}

function verifyPassword(raw, stored) {
  const input = (raw || '').toString();
  const saved = (stored || '').toString();
  if (!saved) return false;
  if (saved.startsWith('scrypt$')) {
    const parts = saved.split('$');
    if (parts.length !== 3) return false;
    const [, salt, hexKey] = parts;
    const derived = crypto.scryptSync(input, salt, 32);
    const savedBuf = Buffer.from(hexKey, 'hex');
    if (derived.length !== savedBuf.length) return false;
    return crypto.timingSafeEqual(derived, savedBuf);
  }
  return input === saved;
}

function base64UrlEncode(input) {
  return Buffer.from(input)
    .toString('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

function base64UrlDecode(str) {
  const padLen = (4 - (str.length % 4)) % 4;
  const base64 = str.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat(padLen);
  return Buffer.from(base64, 'base64').toString('utf8');
}

function signSessionToken(user) {
  const now = Date.now();
  const payload = {
    sub: String(user.id),
    username: String(user.username || ''),
    email: String(user.email || ''),
    iat: now,
    exp: now + SESSION_TTL_MS,
  };
  const payloadB64 = base64UrlEncode(JSON.stringify(payload));
  const sig = crypto
    .createHmac('sha256', SESSION_SECRET)
    .update(`v1.${payloadB64}`)
    .digest();
  return `v1.${payloadB64}.${base64UrlEncode(sig)}`;
}

function verifySessionToken(req) {
  const authHeader = req.headers.authorization || req.headers.Authorization || '';
  if (typeof authHeader !== 'string' || !authHeader.startsWith('Bearer ')) {
    return null;
  }
  const token = authHeader.slice(7).trim();
  const parts = token.split('.');
  if (parts.length !== 3 || parts[0] !== 'v1') return null;
  const [, payloadB64, sigB64] = parts;
  try {
    const expectedSig = crypto
      .createHmac('sha256', SESSION_SECRET)
      .update(`v1.${payloadB64}`)
      .digest();
    const expectedB64 = base64UrlEncode(expectedSig);
    const a = Buffer.from(sigB64, 'utf8');
    const b = Buffer.from(expectedB64, 'utf8');
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      return null;
    }
    const payload = JSON.parse(base64UrlDecode(payloadB64));
    if (!payload || !payload.sub || typeof payload.exp !== 'number' || payload.exp <= Date.now()) {
      return null;
    }
    return payload;
  } catch (_) {
    return null;
  }
}

function getClientIp(req) {
  const fwd = req.headers['x-forwarded-for'];
  if (typeof fwd === 'string' && fwd.trim()) {
    return fwd.split(',')[0].trim();
  }
  return req.socket?.remoteAddress || 'unknown';
}

function checkRateLimit(key, maxRequests, windowMs) {
  if (!globalThis.__findyRateLimits) {
    globalThis.__findyRateLimits = new Map();
  }
  const store = globalThis.__findyRateLimits;
  const now = Date.now();
  const cutoff = now - windowMs;
  const entries = (store.get(key) || []).filter((ts) => ts > cutoff);
  if (entries.length >= maxRequests) {
    store.set(key, entries);
    return false;
  }
  entries.push(now);
  store.set(key, entries);
  return true;
}

function maskPii(str) {
  if (typeof str !== 'string' || !str) return '';
  return str
    .replace(/\b\d{6}-?[1-4]\d{6}\b/g, '******-*******')
    .replace(/\b(?:\d{4}[-\s]?){3}\d{4}\b/g, '****-****-****-****')
    .replace(/\b01[016789]-?\d{3,4}-?\d{4}\b/g, '010-****-****');
}

function cleanText(val, maxLen, applyMask = false) {
  const str = (val || '').toString().trim().slice(0, maxLen);
  return applyMask ? maskPii(str) : str;
}

function sanitizePhotoUri(uri) {
  if (typeof uri !== 'string') return '';
  const trimmed = uri.trim();
  if (!trimmed || trimmed.length > 2000000) return '';
  if (/^https?:\/\//i.test(trimmed)) return trimmed;
  if (/^data:image\/(png|jpeg|jpg|webp);base64,[A-Za-z0-9+/=]+$/i.test(trimmed)) {
    return trimmed;
  }
  return '';
}

function isAllowedOrigin(origin) {
  if (!origin || typeof origin !== 'string') return false;
  return (
    /^https:\/\/findy-1-nine\.vercel\.app$/i.test(origin) ||
    /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin)
  );
}

function getPgPool() {
  if (!Pool || !PG_URL) return null;
  if (!globalThis.__findyPgPool) {
    const isLocal = /localhost|127\.0\.0\.1/i.test(PG_URL);
    globalThis.__findyPgPool = new Pool({
      connectionString: PG_URL,
      max: 5,
      ssl: isLocal ? false : { rejectUnauthorized: false },
    });
  }
  return globalThis.__findyPgPool;
}

async function ensurePgSchema(pool) {
  if (!globalThis.__findyPgSchemaPromise) {
    globalThis.__findyPgSchemaPromise = (async () => {
      await pool.query(`
        CREATE TABLE IF NOT EXISTS users (
          id TEXT PRIMARY KEY,
          username TEXT UNIQUE NOT NULL,
          password_hash TEXT NOT NULL,
          email TEXT,
          created_at_ts TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS items (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          user_name TEXT DEFAULT '사용자',
          name TEXT NOT NULL,
          title TEXT,
          description TEXT DEFAULT '',
          type TEXT DEFAULT 'found',
          status TEXT DEFAULT 'registered',
          category TEXT DEFAULT '기타',
          area_id INTEGER DEFAULT 0,
          area_name TEXT DEFAULT '',
          latitude DOUBLE PRECISION DEFAULT 36.3504,
          longitude DOUBLE PRECISION DEFAULT 127.3845,
          timestamp BIGINT DEFAULT 0,
          photo_uri TEXT DEFAULT '',
          is_favorite INTEGER DEFAULT 0,
          custody_type TEXT DEFAULT 'finder',
          custody_location TEXT DEFAULT '',
          verification_question TEXT DEFAULT '',
          locker_deposit_code TEXT DEFAULT '',
          created_at_ts TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS claims (
          id TEXT PRIMARY KEY,
          item_id TEXT NOT NULL,
          item_title TEXT DEFAULT '',
          requester_id TEXT DEFAULT '',
          requester_name TEXT DEFAULT '',
          keeper_id TEXT DEFAULT '',
          reason TEXT DEFAULT '',
          secret_feature_answer TEXT DEFAULT '',
          status TEXT DEFAULT 'pending',
          requested_at BIGINT DEFAULT 0,
          return_code TEXT DEFAULT '',
          handoff_mode TEXT DEFAULT '',
          meeting_place TEXT DEFAULT '',
          meeting_schedule TEXT DEFAULT '',
          created_at_ts TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS chat_messages (
          id TEXT PRIMARY KEY,
          room_id TEXT NOT NULL,
          item_id TEXT DEFAULT '',
          sender_id TEXT DEFAULT '',
          sender_name TEXT DEFAULT '',
          text TEXT DEFAULT '',
          created_at BIGINT DEFAULT 0,
          handoff_mode TEXT DEFAULT '',
          meeting_place TEXT DEFAULT '',
          meeting_schedule TEXT DEFAULT '',
          locker_pin TEXT DEFAULT '',
          created_at_ts TIMESTAMPTZ DEFAULT NOW()
        );
        CREATE TABLE IF NOT EXISTS reports (
          id TEXT PRIMARY KEY,
          item_id TEXT DEFAULT '',
          reporter_id TEXT DEFAULT '',
          target_user_id TEXT DEFAULT '',
          reason TEXT DEFAULT '',
          status TEXT DEFAULT 'pending',
          created_at BIGINT DEFAULT 0,
          created_at_ts TIMESTAMPTZ DEFAULT NOW()
        );
        ALTER TABLE items ADD COLUMN IF NOT EXISTS boosted_until BIGINT DEFAULT 0;
        CREATE INDEX IF NOT EXISTS idx_items_user_id ON items (user_id);
        CREATE INDEX IF NOT EXISTS idx_items_timestamp ON items (timestamp DESC);
        CREATE INDEX IF NOT EXISTS idx_items_boost ON items (boosted_until DESC, timestamp DESC);
        CREATE INDEX IF NOT EXISTS idx_claims_item_id ON claims (item_id);
        CREATE INDEX IF NOT EXISTS idx_claims_requested_at ON claims (requested_at DESC);
        CREATE INDEX IF NOT EXISTS idx_chat_messages_room_created ON chat_messages (room_id, created_at ASC);
      `);
    })().catch((err) => {
      globalThis.__findyPgSchemaPromise = null;
      throw err;
    });
  }
  return globalThis.__findyPgSchemaPromise;
}

function rowToItem(r, authUser) {
  const photo = sanitizePhotoUri(r.photo_uri || '');
  const name = maskPii(r.name || r.title || '물품');
  const title = maskPii(r.title || name);
  const ownerId = r.user_id || 'user-anonymous';
  const isOwner = Boolean(authUser && authUser.sub === ownerId);
  return {
    id: r.id,
    userId: ownerId,
    userName: r.user_name || '사용자',
    name,
    title,
    description: maskPii(r.description || ''),
    type: r.type || 'found',
    status: r.status || 'registered',
    category: r.category || '기타',
    areaId: Number(r.area_id || 0),
    areaName: maskPii(r.area_name || ''),
    latitude: Number(r.latitude ?? 36.3504),
    longitude: Number(r.longitude ?? 127.3845),
    timestamp: Number(r.timestamp || 0),
    photoUri: photo,
    imageUrl: photo,
    isFavorite: Number(r.is_favorite || 0) === 1,
    custodyType: r.custody_type || 'finder',
    custodyLocation: maskPii(r.custody_location || ''),
    verificationQuestion: r.verification_question || '',
    lockerDepositCode: isOwner ? (r.locker_deposit_code || '') : '',
    boostedUntil: Number(r.boosted_until || 0),
  };
}

function sanitizeFallbackItem(item, authUser) {
  const ownerId = item.userId || 'user-anonymous';
  const isOwner = Boolean(authUser && authUser.sub === ownerId);
  const photo = sanitizePhotoUri(item.photoUri || item.imageUrl || '');
  return {
    ...item,
    name: maskPii(item.name || item.title || '물품'),
    title: maskPii(item.title || item.name || '물품'),
    description: maskPii(item.description || ''),
    areaName: maskPii(item.areaName || ''),
    locationName: maskPii(item.locationName || item.areaName || ''),
    custodyLocation: maskPii(item.custodyLocation || ''),
    photoUri: photo,
    imageUrl: photo,
    lockerDepositCode: isOwner ? (item.lockerDepositCode || '') : '',
    boostedUntil: Number(item.boostedUntil || 0),
  };
}

function rowToClaim(r) {
  return {
    id: r.id,
    itemId: r.item_id || '',
    itemTitle: maskPii(r.item_title || ''),
    requesterId: r.requester_id || '',
    requesterName: r.requester_name || '',
    keeperId: r.keeper_id || '',
    reason: maskPii(r.reason || ''),
    secretFeatureAnswer: r.secret_feature_answer || '',
    status: r.status || 'pending',
    requestedAt: Number(r.requested_at || 0),
    returnCode: r.return_code || '',
    handoffMode: r.handoff_mode || '',
    meetingPlace: r.meeting_place || '',
    meetingSchedule: r.meeting_schedule || '',
  };
}

function rowToChat(r) {
  return {
    id: r.id,
    roomId: r.room_id || '',
    itemId: r.item_id || '',
    senderId: r.sender_id || '',
    senderName: r.sender_name || '',
    text: maskPii(r.text || ''),
    createdAt: Number(r.created_at || 0),
    handoffMode: r.handoff_mode || '',
    meetingPlace: r.meeting_place || '',
    meetingSchedule: r.meeting_schedule || '',
    lockerPin: r.locker_pin || '',
  };
}

// ── Fallback In-Memory + Optional Upstash Redis Store (used only when PG_URL is not configured) ──
function getMemoryStore() {
  if (!globalThis.__findyStore) {
    globalThis.__findyStore = {
      items: [],
      claims: [],
      chats: {},
      users: [],
    };
  }
  return globalThis.__findyStore;
}

async function upstashCommand(args) {
  const url = process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.UPSTASH_REDIS_REST_TOKEN;
  if (!url || !token) return null;
  try {
    const res = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(args),
    });
    if (!res.ok) return null;
    const json = await res.json();
    return json?.result ?? null;
  } catch (_) {
    return null;
  }
}

async function loadFallbackState() {
  const mem = getMemoryStore();
  const raw = await upstashCommand(['GET', 'findy:sync:v1']);
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      mem.items = Array.isArray(parsed.items) ? parsed.items : mem.items;
      mem.claims = Array.isArray(parsed.claims) ? parsed.claims : mem.claims;
      mem.chats = parsed.chats && typeof parsed.chats === 'object' ? parsed.chats : mem.chats;
      mem.users = Array.isArray(parsed.users) ? parsed.users : mem.users;
    } catch (_) {}
  }
  return mem;
}

async function saveFallbackState(state) {
  globalThis.__findyStore = state;
  await upstashCommand(['SET', 'findy:sync:v1', JSON.stringify(state)]);
}

function upsertById(list, entry, maxLen) {
  if (!entry || !entry.id) return list;
  const filtered = list.filter((e) => e && e.id !== entry.id);
  return [entry, ...filtered].slice(0, maxLen);
}

async function canAccessChatRoomPg(pool, roomId, authUser) {
  if (!authUser || !roomId) return false;
  const claimRes = await pool.query(
    'SELECT requester_id, keeper_id FROM claims WHERE id = $1 LIMIT 1',
    [roomId],
  );
  if (claimRes.rows.length > 0) {
    const c = claimRes.rows[0];
    return authUser.sub === c.requester_id || authUser.sub === c.keeper_id;
  }

  const sendersRes = await pool.query(
    'SELECT DISTINCT sender_id FROM chat_messages WHERE room_id = $1',
    [roomId],
  );
  const senders = sendersRes.rows.map((r) => r.sender_id).filter(Boolean);

  if (roomId.startsWith('room-')) {
    const itemId = roomId.slice(5);
    if (itemId) {
      const [itemRes, itemClaimsRes] = await Promise.all([
        pool.query('SELECT user_id FROM items WHERE id = $1 LIMIT 1', [itemId]),
        pool.query(
          'SELECT 1 FROM claims WHERE item_id = $1 AND (requester_id = $2 OR keeper_id = $2) LIMIT 1',
          [itemId, authUser.sub],
        ),
      ]);
      const ownerId = itemRes.rows.length > 0 ? itemRes.rows[0].user_id : '';
      const hasClaim = itemClaimsRes.rows.length > 0;
      if (authUser.sub === ownerId || senders.includes(authUser.sub) || hasClaim) {
        return true;
      }
      const otherSenders = senders.filter((s) => s !== ownerId);
      return otherSenders.length === 0;
    }
  }

  return senders.length === 0 || senders.includes(authUser.sub) || senders.length < 2;
}

function canAccessChatRoomFallback(state, roomId, authUser) {
  if (!authUser || !roomId) return false;
  const claim = (state.claims || []).find((c) => c && c.id === roomId);
  if (claim) {
    return authUser.sub === claim.requesterId || authUser.sub === claim.keeperId;
  }

  const roomMsgs = Array.isArray(state.chats?.[roomId]) ? state.chats[roomId] : [];
  const senders = [...new Set(roomMsgs.map((m) => m && m.senderId).filter(Boolean))];

  if (roomId.startsWith('room-')) {
    const itemId = roomId.slice(5);
    if (itemId) {
      const item = (state.items || []).find((i) => i && i.id === itemId);
      const ownerId = item ? item.userId : '';
      const hasClaim = (state.claims || []).some(
        (c) => c && c.itemId === itemId && (c.requesterId === authUser.sub || c.keeperId === authUser.sub),
      );
      if (authUser.sub === ownerId || senders.includes(authUser.sub) || hasClaim) {
        return true;
      }
      const otherSenders = senders.filter((s) => s !== ownerId);
      return otherSenders.length === 0;
    }
  }

  return senders.length === 0 || senders.includes(authUser.sub) || senders.length < 2;
}

async function handlePostgres(req, res, pool) {
  await ensurePgSchema(pool);
  const authUser = verifySessionToken(req);

  if (req.method === 'GET') {
    const roomId = typeof req.query?.roomId === 'string' ? req.query.roomId : '';
    const limit = Math.min(Math.max(parseInt(req.query?.limit || '80', 10) || 80, 1), MAX_ITEMS);
    const offset = Math.max(parseInt(req.query?.offset || '0', 10) || 0, 0);
    const canReadRoom = authUser && roomId ? await canAccessChatRoomPg(pool, roomId, authUser) : false;
    const [itemsRes, claimsRes, chatsRes, incomingChatsRes] = await Promise.all([
      pool.query(
        'SELECT * FROM items ORDER BY (CASE WHEN COALESCE(boosted_until, 0) > $1 THEN 1 ELSE 0 END) DESC, timestamp DESC LIMIT $2 OFFSET $3',
        [Date.now(), limit, offset],
      ),
      authUser
        ? pool.query(
            'SELECT * FROM claims WHERE requester_id = $1 OR keeper_id = $1 ORDER BY requested_at DESC LIMIT $2',
            [authUser.sub, MAX_CLAIMS],
          )
        : Promise.resolve({ rows: [] }),
      canReadRoom
        ? pool.query(
            'SELECT * FROM chat_messages WHERE room_id = $1 ORDER BY created_at ASC LIMIT $2',
            [roomId, MAX_CHATS_PER_ROOM],
          )
        : Promise.resolve({ rows: [] }),
      authUser
        ? pool.query(
            `SELECT m.* FROM chat_messages m
             WHERE m.sender_id <> $1
               AND (
                 EXISTS (SELECT 1 FROM claims c WHERE c.id = m.room_id AND (c.requester_id = $1 OR c.keeper_id = $1))
                 OR EXISTS (SELECT 1 FROM items i WHERE i.id = m.item_id AND i.user_id = $1)
                 OR EXISTS (SELECT 1 FROM chat_messages cm WHERE cm.room_id = m.room_id AND cm.sender_id = $1)
               )
             ORDER BY m.created_at DESC LIMIT 20`,
            [authUser.sub],
          )
        : Promise.resolve({ rows: [] }),
    ]);

    return res.status(200).json({
      success: true,
      db: 'postgresql',
      persistent: true,
      authenticated: Boolean(authUser),
      serverTime: Date.now(),
      items: itemsRes.rows.map((r) => rowToItem(r, authUser)),
      claims: claimsRes.rows.map(rowToClaim),
      messages: chatsRes.rows.map(rowToChat),
      incomingChats: incomingChatsRes.rows.map(rowToChat),
    });
  }

  if (req.method === 'POST') {
    let body = req.body;
    if (typeof body === 'string') {
      try {
        body = JSON.parse(body);
      } catch (_) {
        body = null;
      }
    }
    if (!body || !body.kind || !body.data) {
      return res.status(400).json({ success: false, message: 'Missing kind or data' });
    }

    const clientIp = getClientIp(req);
    if (!checkRateLimit(`post:${clientIp}`, 80, 60 * 1000)) {
      return res.status(429).json({
        success: false,
        message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
      });
    }

    const { kind, data } = body;

    if (kind === 'register') {
      if (!checkRateLimit(`auth:${clientIp}`, 12, 15 * 60 * 1000)) {
        return res.status(429).json({
          success: false,
          message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
        });
      }
      const userId = cleanText(data.id || `user-${Date.now()}`, 80);
      const username = cleanText(data.username || '', 50);
      const passwordHash = (data.passwordHash || data.password || '').toString();
      const email = cleanText(data.email || username, 120);
      if (username.length < 2 || username.length > 50) {
        return res.status(400).json({
          success: false,
          message: '이름(닉네임)은 2자 이상 50자 이하로 입력해 주세요.',
        });
      }
      if (passwordHash.length < 8) {
        return res.status(400).json({
          success: false,
          message: '보안을 위해 비밀번호는 8자 이상이어야 합니다.',
        });
      }
      try {
        const hashedPw = hashPassword(passwordHash);
        await pool.query(
          'INSERT INTO users (id, username, password_hash, email) VALUES ($1, $2, $3, $4)',
          [userId, username, hashedPw, email],
        );
        const userObj = { id: userId, username, email };
        const token = signSessionToken(userObj);
        return res.status(200).json({
          success: true,
          db: 'postgresql',
          user: userObj,
          token,
        });
      } catch (err) {
        if (err && err.code === '23505') {
          return res.status(400).json({ success: false, message: '이미 존재하는 아이디(Username)입니다.' });
        }
        throw err;
      }
    }

    if (kind === 'login') {
      if (!checkRateLimit(`auth:${clientIp}`, 12, 15 * 60 * 1000)) {
        return res.status(429).json({
          success: false,
          message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
        });
      }
      const username = cleanText(data.username || '', 120);
      const passwordHash = (data.passwordHash || data.password || '').toString();
      const uRes = await pool.query(
        'SELECT id, username, email, password_hash FROM users WHERE (username = $1 OR email = $1) LIMIT 1',
        [username],
      );
      if (uRes.rows.length > 0 && verifyPassword(passwordHash, uRes.rows[0].password_hash)) {
        const u = uRes.rows[0];
        if (!String(u.password_hash || '').startsWith('scrypt$')) {
          const upgraded = hashPassword(passwordHash);
          await pool.query('UPDATE users SET password_hash = $1 WHERE id = $2', [upgraded, u.id]);
        }
        const userObj = { id: u.id, username: u.username, email: u.email || u.username };
        const token = signSessionToken(userObj);
        return res.status(200).json({
          success: true,
          db: 'postgresql',
          user: userObj,
          token,
        });
      }
      return res.status(401).json({ success: false, message: '아이디 또는 비밀번호가 일치하지 않습니다.' });
    }

    if (kind === 'delete_user') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '인증이 필요합니다. 다시 로그인해 주세요.' });
      }
      const userId = (data.id || '').toString().trim();
      const email = (data.email || '').toString().trim();
      if (!userId || authUser.sub !== userId) {
        return res.status(403).json({ success: false, message: '본인 계정만 삭제할 수 있습니다.' });
      }
      await pool.query('DELETE FROM chat_messages WHERE sender_id = $1', [userId]);
      await pool.query('DELETE FROM claims WHERE requester_id = $1', [userId]);
      await pool.query('DELETE FROM items WHERE user_id = $1', [userId]);
      await pool.query(
        "DELETE FROM users WHERE id = $1 OR ($2 <> '' AND (email = $2 OR username = $2))",
        [userId, email],
      );
      return res.status(200).json({
        success: true,
        db: 'postgresql',
        deletedUserId: userId,
      });
    }

    if (kind === 'qr_found_alert') {
      if (!checkRateLimit(`qr:${clientIp}`, 5, 15 * 60 * 1000)) {
        return res.status(429).json({
          success: false,
          message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
        });
      }
      const ownerId = cleanText(data.ownerId || '', 80);
      const itemId = cleanText(data.itemId || 'qr-tag-item', 80);
      const itemName = cleanText(data.itemName || 'Findy QR 등록 소지품', 100, true);
      const finderName = cleanText(data.finderName || 'QR 습득 제보자', 40);
      const place = cleanText(data.place || '', 160, true);
      const message = cleanText(data.message || '', 400, true);
      if (!ownerId || !place) {
        return res.status(400).json({ success: false, message: '소유자 정보 또는 보관 위치를 입력해 주세요.' });
      }
      const alertClaimId = `qr-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`;
      await pool.query(
        `INSERT INTO claims
         (id, item_id, item_title, requester_id, requester_name, keeper_id, reason, secret_feature_answer,
          status, requested_at, return_code, handoff_mode, meeting_place, meeting_schedule)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)`,
        [
          alertClaimId,
          itemId,
          `[QR 스캔 습득 제보] ${itemName}`,
          `qr-finder-${Date.now()}`,
          finderName,
          ownerId,
          message || `${place}에 보관 중입니다.`,
          '웹 QR 스캔 즉시 제보',
          'pending',
          Date.now(),
          '',
          'qr_scan',
          place,
          '즉시 확인 가능',
        ],
      );
      return res.status(200).json({
        success: true,
        db: 'postgresql',
        alertId: alertClaimId,
      });
    }

    if (kind === 'delete_item') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
      }
      const itemId = cleanText(data.id || '', 80);
      if (!itemId) {
        return res.status(400).json({ success: false, message: 'Missing item id' });
      }
      const existingItem = await pool.query('SELECT user_id FROM items WHERE id = $1 LIMIT 1', [itemId]);
      if (existingItem.rows.length > 0 && existingItem.rows[0].user_id !== authUser.sub) {
        return res.status(403).json({
          success: false,
          message: '본인이 등록한 물품만 삭제할 수 있습니다.',
        });
      }
      await pool.query('DELETE FROM claims WHERE item_id = $1', [itemId]);
      await pool.query('DELETE FROM items WHERE id = $1', [itemId]);
      return res.status(200).json({
        success: true,
        db: 'postgresql',
        deletedItemId: itemId,
      });
    }

    if (kind === 'boost_item') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
      }
      const itemId = cleanText(data.id || '', 80);
      const existingItem = await pool.query('SELECT user_id FROM items WHERE id = $1 LIMIT 1', [itemId]);
      if (existingItem.rows.length === 0) {
        return res.status(404).json({ success: false, message: '대상 물품을 찾을 수 없습니다.' });
      }
      if (existingItem.rows[0].user_id !== authUser.sub) {
        return res.status(403).json({ success: false, message: '본인이 등록한 물품만 부스트할 수 있습니다.' });
      }
      const boostedUntil = Date.now() + 24 * 60 * 60 * 1000;
      await pool.query('UPDATE items SET boosted_until = $1 WHERE id = $2', [boostedUntil, itemId]);
      return res.status(200).json({
        success: true,
        db: 'postgresql',
        boostedUntil,
      });
    }

    if (kind === 'report') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
      }
      const reportId = `rep-${Date.now()}-${crypto.randomBytes(2).toString('hex')}`;
      await pool.query(
        'INSERT INTO reports (id, item_id, reporter_id, target_user_id, reason, status, created_at) VALUES ($1,$2,$3,$4,$5,$6,$7)',
        [
          reportId,
          cleanText(data.itemId || '', 80),
          authUser.sub,
          cleanText(data.targetUserId || '', 80),
          cleanText(data.reason || '부적절한 게시글 신고', 300, true),
          'pending',
          Date.now(),
        ],
      );
      return res.status(200).json({
        success: true,
        db: 'postgresql',
        reportId,
      });
    }

    if (kind === 'item') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
      }
      const itemId = cleanText(data.id || `item-${Date.now()}`, 80);
      const existingItem = await pool.query('SELECT user_id FROM items WHERE id = $1 LIMIT 1', [itemId]);
      if (existingItem.rows.length > 0 && existingItem.rows[0].user_id !== authUser.sub) {
        return res.status(403).json({
          success: false,
          message: '본인이 등록한 물품만 수정할 수 있습니다.',
        });
      }
      const name = cleanText(data.name || data.title || '물품', 150, true);
      const title = cleanText(data.title || name, 150, true);
      const photoUri = sanitizePhotoUri(data.photoUri || data.imageUrl || '');
      const areaName = cleanText(data.areaName || data.locationName || '', 200, true);
      await pool.query(
        `INSERT INTO items
         (id, user_id, user_name, name, title, description, type, status, category, area_id, area_name,
          latitude, longitude, timestamp, photo_uri, is_favorite, custody_type, custody_location,
          verification_question, locker_deposit_code)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20)
         ON CONFLICT (id) DO UPDATE SET
           user_id = EXCLUDED.user_id,
           user_name = EXCLUDED.user_name,
           name = EXCLUDED.name,
           title = EXCLUDED.title,
           description = EXCLUDED.description,
           type = EXCLUDED.type,
           status = EXCLUDED.status,
           category = EXCLUDED.category,
           area_id = EXCLUDED.area_id,
           area_name = EXCLUDED.area_name,
           latitude = EXCLUDED.latitude,
           longitude = EXCLUDED.longitude,
           timestamp = EXCLUDED.timestamp,
           photo_uri = EXCLUDED.photo_uri,
           is_favorite = EXCLUDED.is_favorite,
           custody_type = EXCLUDED.custody_type,
           custody_location = EXCLUDED.custody_location,
           verification_question = EXCLUDED.verification_question,
           locker_deposit_code = EXCLUDED.locker_deposit_code`,
        [
          itemId,
          authUser.sub,
          cleanText(data.userName || authUser.username || '사용자', 60),
          name,
          title,
          cleanText(data.description || '', 2000, true),
          cleanText(data.type || 'found', 20),
          cleanText(data.status || 'registered', 30),
          cleanText(data.category || '기타', 40),
          Number(data.areaId || 0),
          areaName,
          Number(data.latitude ?? 36.3504),
          Number(data.longitude ?? 127.3845),
          Number(data.timestamp || Date.now()),
          photoUri,
          data.isFavorite ? 1 : 0,
          cleanText(data.custodyType || 'finder', 30),
          cleanText(data.custodyLocation || '', 300, true),
          cleanText(data.verificationQuestion || '', 300),
          cleanText(data.lockerDepositCode || '', 120),
        ],
      );
    } else if (kind === 'claim') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
      }
      const claimId = cleanText(data.id || `claim-${Date.now()}`, 80);
      const existingClaim = await pool.query(
        'SELECT requester_id, keeper_id FROM claims WHERE id = $1 LIMIT 1',
        [claimId],
      );
      let requesterId = authUser.sub;
      let keeperId = cleanText(data.keeperId || '', 80);
      if (existingClaim.rows.length > 0) {
        const row = existingClaim.rows[0];
        if (authUser.sub !== row.requester_id && authUser.sub !== row.keeper_id) {
          return res.status(403).json({
            success: false,
            message: '해당 수령 요청을 수정할 권한이 없습니다.',
          });
        }
        requesterId = row.requester_id;
        keeperId = row.keeper_id;
      }
      await pool.query(
        `INSERT INTO claims
         (id, item_id, item_title, requester_id, requester_name, keeper_id, reason, secret_feature_answer,
          status, requested_at, return_code, handoff_mode, meeting_place, meeting_schedule)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)
         ON CONFLICT (id) DO UPDATE SET
           item_id = EXCLUDED.item_id,
           item_title = EXCLUDED.item_title,
           requester_id = EXCLUDED.requester_id,
           requester_name = EXCLUDED.requester_name,
           keeper_id = EXCLUDED.keeper_id,
           reason = EXCLUDED.reason,
           secret_feature_answer = EXCLUDED.secret_feature_answer,
           status = EXCLUDED.status,
           requested_at = EXCLUDED.requested_at,
           return_code = EXCLUDED.return_code,
           handoff_mode = EXCLUDED.handoff_mode,
           meeting_place = EXCLUDED.meeting_place,
           meeting_schedule = EXCLUDED.meeting_schedule`,
        [
          claimId,
          cleanText(data.itemId || '', 80),
          cleanText(data.itemTitle || '', 150, true),
          requesterId,
          cleanText(data.requesterName || authUser.username || '', 60),
          keeperId,
          cleanText(data.reason || '', 1000, true),
          cleanText(data.secretFeatureAnswer || '', 500),
          cleanText(data.status || 'pending', 30),
          Number(data.requestedAt || Date.now()),
          cleanText(data.returnCode || '', 20),
          cleanText(data.handoffMode || '', 30),
          cleanText(data.meetingPlace || '', 200),
          cleanText(data.meetingSchedule || '', 120),
        ],
      );
    } else if (kind === 'chat') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
      }
      const msgId = cleanText(data.id || `msg-${Date.now()}`, 80);
      const roomId = cleanText(data.roomId || 'default', 120);
      if (!(await canAccessChatRoomPg(pool, roomId, authUser))) {
        return res.status(403).json({
          success: false,
          message: '해당 1:1 채팅방에 접근 권한이 없습니다.',
        });
      }
      await pool.query(
        `INSERT INTO chat_messages
         (id, room_id, item_id, sender_id, sender_name, text, created_at, handoff_mode, meeting_place, meeting_schedule, locker_pin)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
         ON CONFLICT (id) DO UPDATE SET
           room_id = EXCLUDED.room_id,
           item_id = EXCLUDED.item_id,
           sender_id = EXCLUDED.sender_id,
           sender_name = EXCLUDED.sender_name,
           text = EXCLUDED.text,
           created_at = EXCLUDED.created_at,
           handoff_mode = EXCLUDED.handoff_mode,
           meeting_place = EXCLUDED.meeting_place,
           meeting_schedule = EXCLUDED.meeting_schedule,
           locker_pin = EXCLUDED.locker_pin`,
        [
          msgId,
          roomId,
          cleanText(data.itemId || '', 80),
          authUser.sub,
          cleanText(data.senderName || authUser.username || '', 60),
          cleanText(data.text || '', 1000, true),
          Number(data.createdAt || Date.now()),
          cleanText(data.handoffMode || '', 30),
          cleanText(data.meetingPlace || '', 200),
          cleanText(data.meetingSchedule || '', 120),
          cleanText(data.lockerPin || '', 80),
        ],
      );
    } else {
      return res.status(400).json({ success: false, message: `Unknown kind: ${kind}` });
    }

    const [itemsRes, claimsRes, chatsRes] = await Promise.all([
      pool.query(
        'SELECT * FROM items ORDER BY (CASE WHEN COALESCE(boosted_until, 0) > $1 THEN 1 ELSE 0 END) DESC, timestamp DESC LIMIT $2',
        [Date.now(), MAX_ITEMS],
      ),
      pool.query(
        'SELECT * FROM claims WHERE requester_id = $1 OR keeper_id = $1 ORDER BY requested_at DESC LIMIT $2',
        [authUser.sub, MAX_CLAIMS],
      ),
      kind === 'chat'
        ? pool.query(
            'SELECT * FROM chat_messages WHERE room_id = $1 ORDER BY created_at ASC LIMIT $2',
            [cleanText(data.roomId || 'default', 120), MAX_CHATS_PER_ROOM],
          )
        : Promise.resolve({ rows: [] }),
    ]);

    return res.status(200).json({
      success: true,
      db: 'postgresql',
      persistent: true,
      items: itemsRes.rows.map((r) => rowToItem(r, authUser)),
      claims: claimsRes.rows.map(rowToClaim),
      messages: chatsRes.rows.map(rowToChat),
    });
  }

  return res.status(405).json({ success: false, message: 'Method not allowed' });
}

module.exports = async (req, res) => {
  const origin = req.headers.origin;
  if (isAllowedOrigin(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
  }
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const pgPool = getPgPool();
  if (pgPool) {
    try {
      return await handlePostgres(req, res, pgPool);
    } catch (err) {
      console.error('[Findy API Error]', err);
      return res.status(500).json({
        success: false,
        db: 'postgresql',
        message: '서버 처리 중 오류가 발생했습니다.',
      });
    }
  }

  const state = await loadFallbackState();
  const fallbackDb = process.env.UPSTASH_REDIS_REST_URL ? 'upstash' : 'memory';
  const authUser = verifySessionToken(req);

  if (req.method === 'GET') {
    const roomId = typeof req.query?.roomId === 'string' ? req.query.roomId : '';
    const limit = Math.min(Math.max(parseInt(req.query?.limit || '80', 10) || 80, 1), MAX_ITEMS);
    const offset = Math.max(parseInt(req.query?.offset || '0', 10) || 0, 0);
    const nowTs = Date.now();
    const sortedFallbackItems = [...(state.items || [])].sort((a, b) => {
      const aBoost = Number(a?.boostedUntil || 0) > nowTs ? 1 : 0;
      const bBoost = Number(b?.boostedUntil || 0) > nowTs ? 1 : 0;
      if (aBoost !== bBoost) return bBoost - aBoost;
      return Number(b?.timestamp || 0) - Number(a?.timestamp || 0);
    });
    const scopedClaims = authUser
      ? state.claims.filter((c) => c && (c.requesterId === authUser.sub || c.keeperId === authUser.sub))
      : [];
    const canReadRoom = authUser && roomId ? canAccessChatRoomFallback(state, roomId, authUser) : false;
    const messages = canReadRoom
      ? (state.chats[roomId] || []).map((m) => ({ ...m, text: maskPii(m.text || '') }))
      : [];
    const incomingChats = [];
    if (authUser) {
      const userClaimIds = new Set(scopedClaims.map((c) => c.id));
      const userItemIds = new Set(
        (state.items || []).filter((i) => i && i.userId === authUser.sub).map((i) => i.id),
      );
      Object.entries(state.chats || {}).forEach(([rId, msgs]) => {
        if (!Array.isArray(msgs)) return;
        const isParticipant =
          userClaimIds.has(rId) ||
          msgs.some((m) => m && m.senderId === authUser.sub) ||
          msgs.some((m) => m && userItemIds.has(m.itemId));
        if (!isParticipant) return;
        msgs.forEach((m) => {
          if (m && m.senderId !== authUser.sub) {
            incomingChats.push({ ...m, text: maskPii(m.text || '') });
          }
        });
      });
      incomingChats.sort((a, b) => (b.createdAt || 0) - (a.createdAt || 0));
    }
    return res.status(200).json({
      success: true,
      db: fallbackDb,
      persistent: Boolean(process.env.UPSTASH_REDIS_REST_URL),
      authenticated: Boolean(authUser),
      serverTime: Date.now(),
      items: sortedFallbackItems.slice(offset, offset + limit).map((i) => sanitizeFallbackItem(i, authUser)),
      claims: scopedClaims,
      messages,
      incomingChats: incomingChats.slice(0, 20),
    });
  }

  if (req.method === 'POST') {
    let body = req.body;
    if (typeof body === 'string') {
      try {
        body = JSON.parse(body);
      } catch (_) {
        body = null;
      }
    }
    if (!body || !body.kind || !body.data) {
      return res.status(400).json({ success: false, message: 'Missing kind or data' });
    }

    const clientIp = getClientIp(req);
    if (!checkRateLimit(`post:${clientIp}`, 80, 60 * 1000)) {
      return res.status(429).json({
        success: false,
        message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
      });
    }

    const { kind, data } = body;
    if (kind === 'register') {
      if (!checkRateLimit(`auth:${clientIp}`, 12, 15 * 60 * 1000)) {
        return res.status(429).json({
          success: false,
          message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
        });
      }
      const userId = cleanText(data.id || `user-${Date.now()}`, 80);
      const username = cleanText(data.username || '', 50);
      const passwordHash = (data.passwordHash || data.password || '').toString();
      const email = cleanText(data.email || username, 120);
      if (username.length < 2 || username.length > 50) {
        return res.status(400).json({
          success: false,
          message: '이름(닉네임)은 2자 이상 50자 이하로 입력해 주세요.',
        });
      }
      if (passwordHash.length < 8) {
        return res.status(400).json({
          success: false,
          message: '보안을 위해 비밀번호는 8자 이상이어야 합니다.',
        });
      }
      const dup = (state.users || []).some((u) => u.username === username);
      if (dup) {
        return res.status(400).json({ success: false, message: '이미 존재하는 아이디(Username)입니다.' });
      }
      const userObj = { id: userId, username, passwordHash: hashPassword(passwordHash), email };
      state.users = upsertById(state.users || [], userObj, 500);
      await saveFallbackState(state);
      const safeUser = { id: userId, username, email };
      return res.status(200).json({
        success: true,
        db: fallbackDb,
        user: safeUser,
        token: signSessionToken(safeUser),
      });
    }
    if (kind === 'login') {
      if (!checkRateLimit(`auth:${clientIp}`, 12, 15 * 60 * 1000)) {
        return res.status(429).json({
          success: false,
          message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
        });
      }
      const username = cleanText(data.username || '', 120);
      const passwordHash = (data.passwordHash || data.password || '').toString();
      const matched = (state.users || []).find(
        (u) => (u.username === username || u.email === username) && verifyPassword(passwordHash, u.passwordHash),
      );
      if (matched) {
        if (!String(matched.passwordHash || '').startsWith('scrypt$')) {
          matched.passwordHash = hashPassword(passwordHash);
          await saveFallbackState(state);
        }
        const safeUser = { id: matched.id, username: matched.username, email: matched.email };
        return res.status(200).json({
          success: true,
          db: fallbackDb,
          user: safeUser,
          token: signSessionToken(safeUser),
        });
      }
      return res.status(401).json({ success: false, message: '아이디 또는 비밀번호가 일치하지 않습니다.' });
    }
    if (kind === 'delete_user') {
      if (!authUser) {
        return res.status(401).json({ success: false, message: '인증이 필요합니다. 다시 로그인해 주세요.' });
      }
      const userId = (data.id || '').toString().trim();
      const email = (data.email || '').toString().trim();
      if (!userId || authUser.sub !== userId) {
        return res.status(403).json({ success: false, message: '본인 계정만 삭제할 수 있습니다.' });
      }
      state.users = (state.users || []).filter(
        (u) => u.id !== userId && (!email || (u.email !== email && u.username !== email)),
      );
      state.items = (state.items || []).filter((i) => i.userId !== userId);
      state.claims = (state.claims || []).filter((c) => c.requesterId !== userId);
      Object.keys(state.chats || {}).forEach((room) => {
        state.chats[room] = (state.chats[room] || []).filter((m) => m.senderId !== userId);
      });
      await saveFallbackState(state);
      return res.status(200).json({
        success: true,
        db: fallbackDb,
        deletedUserId: userId,
      });
    }
    if (kind === 'qr_found_alert') {
      if (!checkRateLimit(`qr:${clientIp}`, 5, 15 * 60 * 1000)) {
        return res.status(429).json({
          success: false,
          message: '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
        });
      }
      const ownerId = cleanText(data.ownerId || '', 80);
      const itemId = cleanText(data.itemId || 'qr-tag-item', 80);
      const itemName = cleanText(data.itemName || 'Findy QR 등록 소지품', 100, true);
      const finderName = cleanText(data.finderName || 'QR 습득 제보자', 40);
      const place = cleanText(data.place || '', 160, true);
      const message = cleanText(data.message || '', 400, true);
      if (!ownerId || !place) {
        return res.status(400).json({ success: false, message: '소유자 정보 또는 보관 위치를 입력해 주세요.' });
      }
      const alertClaim = {
        id: `qr-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`,
        itemId,
        itemTitle: `[QR 스캔 습득 제보] ${itemName}`,
        requesterId: `qr-finder-${Date.now()}`,
        requesterName: finderName,
        keeperId: ownerId,
        reason: message || `${place}에 보관 중입니다.`,
        secretFeatureAnswer: '웹 QR 스캔 즉시 제보',
        status: 'pending',
        requestedAt: Date.now(),
        returnCode: '',
        handoffMode: 'qr_scan',
        meetingPlace: place,
        meetingSchedule: '즉시 확인 가능',
      };
      state.claims = upsertById(state.claims || [], alertClaim, MAX_CLAIMS);
      await saveFallbackState(state);
      return res.status(200).json({
        success: true,
        db: fallbackDb,
        alertId: alertClaim.id,
      });
    }
    if (!authUser) {
      return res.status(401).json({ success: false, message: '로그인 인증이 필요합니다.' });
    }
    if (kind === 'delete_item') {
      const itemId = cleanText(data.id || '', 80);
      const existing = (state.items || []).find((i) => i && i.id === itemId);
      if (existing && existing.userId && existing.userId !== authUser.sub) {
        return res.status(403).json({ success: false, message: '본인이 등록한 물품만 삭제할 수 있습니다.' });
      }
      state.items = (state.items || []).filter((i) => i && i.id !== itemId);
      state.claims = (state.claims || []).filter((c) => c && c.itemId !== itemId);
      await saveFallbackState(state);
      return res.status(200).json({ success: true, db: fallbackDb, deletedItemId: itemId });
    }
    if (kind === 'boost_item') {
      const itemId = cleanText(data.id || '', 80);
      const existing = (state.items || []).find((i) => i && i.id === itemId);
      if (!existing) {
        return res.status(404).json({ success: false, message: '대상 물품을 찾을 수 없습니다.' });
      }
      if (existing.userId && existing.userId !== authUser.sub) {
        return res.status(403).json({ success: false, message: '본인이 등록한 물품만 부스트할 수 있습니다.' });
      }
      const boostedUntil = Date.now() + 24 * 60 * 60 * 1000;
      existing.boostedUntil = boostedUntil;
      await saveFallbackState(state);
      return res.status(200).json({ success: true, db: fallbackDb, boostedUntil });
    }
    if (kind === 'report') {
      state.reports = Array.isArray(state.reports) ? state.reports : [];
      const rep = {
        id: `rep-${Date.now()}-${crypto.randomBytes(2).toString('hex')}`,
        itemId: cleanText(data.itemId || '', 80),
        reporterId: authUser.sub,
        targetUserId: cleanText(data.targetUserId || '', 80),
        reason: cleanText(data.reason || '부적절한 게시글 신고', 300, true),
        status: 'pending',
        createdAt: Date.now(),
      };
      state.reports = upsertById(state.reports, rep, 200);
      await saveFallbackState(state);
      return res.status(200).json({ success: true, db: fallbackDb, reportId: rep.id });
    }
    if (kind === 'item') {
      const existing = state.items.find((i) => i && i.id === data.id);
      if (existing && existing.userId && existing.userId !== authUser.sub) {
        return res.status(403).json({
          success: false,
          message: '본인이 등록한 물품만 수정할 수 있습니다.',
        });
      }
      const photoUri = sanitizePhotoUri(data.photoUri || data.imageUrl || '');
      const cleanItem = {
        ...data,
        id: cleanText(data.id || `item-${Date.now()}`, 80),
        userId: authUser.sub,
        userName: cleanText(data.userName || authUser.username || '사용자', 60),
        name: cleanText(data.name || data.title || '물품', 150, true),
        title: cleanText(data.title || data.name || '물품', 150, true),
        description: cleanText(data.description || '', 2000, true),
        areaName: cleanText(data.areaName || data.locationName || '', 200, true),
        custodyLocation: cleanText(data.custodyLocation || '', 300, true),
        photoUri,
        imageUrl: photoUri,
      };
      state.items = upsertById(state.items, cleanItem, MAX_ITEMS);
    } else if (kind === 'claim') {
      const existing = state.claims.find((c) => c && c.id === data.id);
      if (existing && authUser.sub !== existing.requesterId && authUser.sub !== existing.keeperId) {
        return res.status(403).json({
          success: false,
          message: '해당 수령 요청을 수정할 권한이 없습니다.',
        });
      }
      const cleanClaim = {
        ...data,
        id: cleanText(data.id || `claim-${Date.now()}`, 80),
        requesterId: existing ? existing.requesterId : authUser.sub,
        keeperId: existing ? existing.keeperId : cleanText(data.keeperId || '', 80),
        itemTitle: cleanText(data.itemTitle || '', 150, true),
        reason: cleanText(data.reason || '', 1000, true),
      };
      state.claims = upsertById(state.claims, cleanClaim, MAX_CLAIMS);
    } else if (kind === 'chat') {
      const roomId = cleanText(data.roomId || 'default', 120);
      if (!canAccessChatRoomFallback(state, roomId, authUser)) {
        return res.status(403).json({
          success: false,
          message: '해당 1:1 채팅방에 접근 권한이 없습니다.',
        });
      }
      const cleanChat = {
        ...data,
        id: cleanText(data.id || `msg-${Date.now()}`, 80),
        roomId,
        senderId: authUser.sub,
        senderName: cleanText(data.senderName || authUser.username || '', 60),
        text: cleanText(data.text || '', 1000, true),
      };
      const existing = Array.isArray(state.chats[roomId]) ? state.chats[roomId] : [];
      const deduped = existing.filter((m) => m && m.id !== cleanChat.id);
      deduped.push(cleanChat);
      deduped.sort((a, b) => (a.createdAt || 0) - (b.createdAt || 0));
      state.chats[roomId] = deduped.slice(-MAX_CHATS_PER_ROOM);
    } else {
      return res.status(400).json({ success: false, message: `Unknown kind: ${kind}` });
    }

    await saveFallbackState(state);
    const scopedClaims = state.claims.filter(
      (c) => c && (c.requesterId === authUser.sub || c.keeperId === authUser.sub),
    );
    return res.status(200).json({
      success: true,
      db: fallbackDb,
      items: state.items.map((i) => sanitizeFallbackItem(i, authUser)),
      claims: scopedClaims,
      messages: kind === 'chat' ? (state.chats[cleanText(data.roomId || 'default', 120)] || []) : [],
    });
  }

  return res.status(405).json({ success: false, message: 'Method not allowed' });
};
