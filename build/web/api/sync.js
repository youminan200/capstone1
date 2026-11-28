// Vercel Serverless API for cross-device Findy item, claim, and chat synchronization
const MAX_ITEMS = 200;
const MAX_CLAIMS = 200;
const MAX_CHATS_PER_ROOM = 120;

function getMemoryStore() {
  if (!globalThis.__findyStore) {
    globalThis.__findyStore = {
      items: [],
      claims: [],
      chats: {},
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

async function loadState() {
  const mem = getMemoryStore();
  const raw = await upstashCommand(['GET', 'findy:sync:v1']);
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      mem.items = Array.isArray(parsed.items) ? parsed.items : mem.items;
      mem.claims = Array.isArray(parsed.claims) ? parsed.claims : mem.claims;
      mem.chats = parsed.chats && typeof parsed.chats === 'object' ? parsed.chats : mem.chats;
    } catch (_) {}
  }
  return mem;
}

async function saveState(state) {
  globalThis.__findyStore = state;
  await upstashCommand(['SET', 'findy:sync:v1', JSON.stringify(state)]);
}

function upsertById(list, entry, maxLen) {
  if (!entry || !entry.id) return list;
  const filtered = list.filter((e) => e && e.id !== entry.id);
  return [entry, ...filtered].slice(0, maxLen);
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const state = await loadState();

  if (req.method === 'GET') {
    const roomId = typeof req.query?.roomId === 'string' ? req.query.roomId : '';
    const messages = roomId ? (state.chats[roomId] || []) : [];
    return res.status(200).json({
      success: true,
      items: state.items,
      claims: state.claims,
      messages,
      persistent: Boolean(process.env.UPSTASH_REDIS_REST_URL),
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

    await saveState(state);
    return res.status(200).json({
      success: true,
      items: state.items,
      claims: state.claims,
      messages: kind === 'chat' ? (state.chats[data.roomId] || []) : [],
    });
  }

  return res.status(405).json({ success: false, message: 'Method not allowed' });
};

