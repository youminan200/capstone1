// Vercel Serverless API for Findy (PostgreSQL-backed with Upstash/Memory fallback)
const crypto = require('crypto');

let Pool = null;
try {
  ({ Pool } = require('pg'));
} catch (_) {
  Pool = null;
}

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

const MAX_ITEMS = 200;
const MAX_CLAIMS = 200;
const MAX_CHATS_PER_ROOM = 120;

const PG_URL =
  process.env.POSTGRES_URL ||
  process.env.DATABASE_URL ||
  process.env.POSTGRES_PRISMA_URL ||
  '';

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
        CREATE INDEX IF NOT EXISTS idx_items_user_id ON items (user_id);
        CREATE INDEX IF NOT EXISTS idx_items_timestamp ON items (timestamp DESC);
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

function rowToItem(r) {
  const photo = r.photo_uri || '';
  const name = r.name || r.title || '물품';
  const title = r.title || name;
  return {
    id: r.id,
    userId: r.user_id || 'user-anonymous',
    userName: r.user_name || '사용자',
    name,
    title,
    description: r.description || '',
    type: r.type || 'found',
    status: r.status || 'registered',
    category: r.category || '기타',
    areaId: Number(r.area_id || 0),
    areaName: r.area_name || '',
    latitude: Number(r.latitude ?? 36.3504),
    longitude: Number(r.longitude ?? 127.3845),
    timestamp: Number(r.timestamp || 0),
    photoUri: photo,
    imageUrl: photo,
    isFavorite: Number(r.is_favorite || 0) === 1,
    custodyType: r.custody_type || 'finder',
    custodyLocation: r.custody_location || '',
    verificationQuestion: r.verification_question || '',
    lockerDepositCode: r.locker_deposit_code || '',
  };
}

function rowToClaim(r) {
  return {
    id: r.id,
    itemId: r.item_id || '',
    itemTitle: r.item_title || '',
    requesterId: r.requester_id || '',
    requesterName: r.requester_name || '',
    keeperId: r.keeper_id || '',
    reason: r.reason || '',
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
    text: r.text || '',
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

async function handlePostgres(req, res, pool) {
  await ensurePgSchema(pool);

  if (req.method === 'GET') {
    const roomId = typeof req.query?.roomId === 'string' ? req.query.roomId : '';
    const [itemsRes, claimsRes, chatsRes] = await Promise.all([
      pool.query('SELECT * FROM items ORDER BY timestamp DESC LIMIT $1', [MAX_ITEMS]),
      pool.query('SELECT * FROM claims ORDER BY requested_at DESC LIMIT $1', [MAX_CLAIMS]),
      roomId
        ? pool.query(
            'SELECT * FROM chat_messages WHERE room_id = $1 ORDER BY created_at ASC LIMIT $2',
            [roomId, MAX_CHATS_PER_ROOM],
          )
        : Promise.resolve({ rows: [] }),
    ]);

    return res.status(200).json({
      success: true,
      db: 'postgresql',
      persistent: true,
      items: itemsRes.rows.map(rowToItem),
      claims: claimsRes.rows.map(rowToClaim),
      messages: chatsRes.rows.map(rowToChat),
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

    const { kind, data } = body;

    if (kind === 'register') {
      const userId = data.id || `user-${Date.now()}`;
      const username = (data.username || '').trim();
      const passwordHash = data.passwordHash || data.password || '';
      const email = (data.email || username).trim();
      if (!username || !passwordHash) {
        return res.status(400).json({ success: false, message: 'Missing username or password' });
      }
      try {
        const hashedPw = hashPassword(passwordHash);
        await pool.query(
          'INSERT INTO users (id, username, password_hash, email) VALUES ($1, $2, $3, $4)',
          [userId, username, hashedPw, email],
        );
        return res.status(200).json({
          success: true,
          db: 'postgresql',
          user: { id: userId, username, email },
        });
      } catch (err) {
        if (err && err.code === '23505') {
          return res.status(400).json({ success: false, message: '이미 존재하는 아이디(Username)입니다.' });
        }
        throw err;
      }
    }

    if (kind === 'login') {
      const username = (data.username || '').trim();
      const passwordHash = data.passwordHash || data.password || '';
      const uRes = await pool.query(
        'SELECT id, username, email, password_hash FROM users WHERE (username = $1 OR email = $1) LIMIT 1',
        [username],
      );
      if (uRes.rows.length > 0 && verifyPassword(passwordHash, uRes.rows[0].password_hash)) {
        const u = uRes.rows[0];
        return res.status(200).json({
          success: true,
          db: 'postgresql',
          user: { id: u.id, username: u.username, email: u.email || u.username },
        });
      }
      return res.status(401).json({ success: false, message: '아이디 또는 비밀번호가 일치하지 않습니다.' });
    }

    if (kind === 'delete_user') {
      const userId = (data.id || '').toString().trim();
      const email = (data.email || '').toString().trim();
      if (!userId && !email) {
        return res.status(400).json({ success: false, message: 'Missing user id or email' });
      }
      if (userId) {
        await pool.query('DELETE FROM chat_messages WHERE sender_id = $1', [userId]);
        await pool.query('DELETE FROM claims WHERE requester_id = $1', [userId]);
        await pool.query('DELETE FROM items WHERE user_id = $1', [userId]);
      }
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

    if (kind === 'item') {
      const itemId = data.id || `item-${Date.now()}`;
      const name = data.name || data.title || '물품';
      const title = data.title || name;
      const photoUri = data.photoUri || data.imageUrl || '';
      const areaName = data.areaName || data.locationName || '';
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
          data.userId || 'user-anonymous',
          data.userName || '사용자',
          name,
          title,
          data.description || '',
          data.type || 'found',
          data.status || 'registered',
          data.category || '기타',
          Number(data.areaId || 0),
          areaName,
          Number(data.latitude ?? 36.3504),
          Number(data.longitude ?? 127.3845),
          Number(data.timestamp || Date.now()),
          photoUri,
          data.isFavorite ? 1 : 0,
          data.custodyType || 'finder',
          data.custodyLocation || '',
          data.verificationQuestion || '',
          data.lockerDepositCode || '',
        ],
      );
    } else if (kind === 'claim') {
      const claimId = data.id || `claim-${Date.now()}`;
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
          data.itemId || '',
          data.itemTitle || '',
          data.requesterId || '',
          data.requesterName || '',
          data.keeperId || '',
          data.reason || '',
          data.secretFeatureAnswer || '',
          data.status || 'pending',
          Number(data.requestedAt || Date.now()),
          data.returnCode || '',
          data.handoffMode || '',
          data.meetingPlace || '',
          data.meetingSchedule || '',
        ],
      );
    } else if (kind === 'chat') {
      const msgId = data.id || `msg-${Date.now()}`;
      const roomId = (data.roomId || 'default').toString();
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
          data.itemId || '',
          data.senderId || '',
          data.senderName || '',
          data.text || '',
          Number(data.createdAt || Date.now()),
          data.handoffMode || '',
          data.meetingPlace || '',
          data.meetingSchedule || '',
          data.lockerPin || '',
        ],
      );
    } else {
      return res.status(400).json({ success: false, message: `Unknown kind: ${kind}` });
    }

    const [itemsRes, claimsRes, chatsRes] = await Promise.all([
      pool.query('SELECT * FROM items ORDER BY timestamp DESC LIMIT $1', [MAX_ITEMS]),
      pool.query('SELECT * FROM claims ORDER BY requested_at DESC LIMIT $1', [MAX_CLAIMS]),
      kind === 'chat'
        ? pool.query(
            'SELECT * FROM chat_messages WHERE room_id = $1 ORDER BY created_at ASC LIMIT $2',
            [(data.roomId || 'default').toString(), MAX_CHATS_PER_ROOM],
          )
        : Promise.resolve({ rows: [] }),
    ]);

    return res.status(200).json({
      success: true,
      db: 'postgresql',
      persistent: true,
      items: itemsRes.rows.map(rowToItem),
      claims: claimsRes.rows.map(rowToClaim),
      messages: chatsRes.rows.map(rowToChat),
    });
  }

  return res.status(405).json({ success: false, message: 'Method not allowed' });
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const pgPool = getPgPool();
  if (pgPool) {
    try {
      return await handlePostgres(req, res, pgPool);
    } catch (err) {
      return res.status(500).json({
        success: false,
        db: 'postgresql',
        message: err?.message || 'PostgreSQL error',
      });
    }
  }

  const state = await loadFallbackState();
  const fallbackDb = process.env.UPSTASH_REDIS_REST_URL ? 'upstash' : 'memory';

  if (req.method === 'GET') {
    const roomId = typeof req.query?.roomId === 'string' ? req.query.roomId : '';
    const messages = roomId ? (state.chats[roomId] || []) : [];
    return res.status(200).json({
      success: true,
      db: fallbackDb,
      persistent: Boolean(process.env.UPSTASH_REDIS_REST_URL),
      items: state.items,
      claims: state.claims,
      messages,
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

    const { kind, data } = body;
    if (kind === 'register') {
      const userId = data.id || `user-${Date.now()}`;
      const username = (data.username || '').trim();
      const passwordHash = data.passwordHash || data.password || '';
      const email = (data.email || username).trim();
      const dup = (state.users || []).some((u) => u.username === username);
      if (dup) {
        return res.status(400).json({ success: false, message: '이미 존재하는 아이디(Username)입니다.' });
      }
      const userObj = { id: userId, username, passwordHash: hashPassword(passwordHash), email };
      state.users = upsertById(state.users || [], userObj, 500);
      await saveFallbackState(state);
      return res.status(200).json({
        success: true,
        db: fallbackDb,
        user: { id: userId, username, email },
      });
    }
    if (kind === 'login') {
      const username = (data.username || '').trim();
      const passwordHash = data.passwordHash || data.password || '';
      const matched = (state.users || []).find(
        (u) => (u.username === username || u.email === username) && verifyPassword(passwordHash, u.passwordHash),
      );
      if (matched) {
        return res.status(200).json({
          success: true,
          db: fallbackDb,
          user: { id: matched.id, username: matched.username, email: matched.email },
        });
      }
      return res.status(401).json({ success: false, message: '아이디 또는 비밀번호가 일치하지 않습니다.' });
    }
    if (kind === 'delete_user') {
      const userId = (data.id || '').toString().trim();
      const email = (data.email || '').toString().trim();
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
    if (kind === 'item') {
      state.items = upsertById(state.items, data, MAX_ITEMS);
    } else if (kind === 'claim') {
      state.claims = upsertById(state.claims, data, MAX_CLAIMS);
    } else if (kind === 'chat') {
      const roomId = (data.roomId || 'default').toString();
      const existing = Array.isArray(state.chats[roomId]) ? state.chats[roomId] : [];
      const deduped = existing.filter((m) => m && m.id !== data.id);
      deduped.push(data);
      deduped.sort((a, b) => (a.createdAt || 0) - (b.createdAt || 0));
      state.chats[roomId] = deduped.slice(-MAX_CHATS_PER_ROOM);
    } else {
      return res.status(400).json({ success: false, message: `Unknown kind: ${kind}` });
    }

    await saveFallbackState(state);
    return res.status(200).json({
      success: true,
      db: fallbackDb,
      items: state.items,
      claims: state.claims,
      messages: kind === 'chat' ? (state.chats[data.roomId] || []) : [],
    });
  }

  return res.status(405).json({ success: false, message: 'Method not allowed' });
};
