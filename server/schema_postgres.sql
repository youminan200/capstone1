-- Findy PostgreSQL Schema (Compatible with local Docker/PostgreSQL, Neon, Supabase, and Vercel Postgres)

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

