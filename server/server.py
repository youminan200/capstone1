from flask import Flask, request, jsonify, render_template_string
from flask_cors import CORS
import hashlib
import hmac
import os
import secrets
import sqlite3
import time

app = Flask(__name__)
CORS(app)  # 앱 및 웹에서의 크로스 오리진 요청 허용


def _load_dotenv_file(env_path):
    if not os.path.exists(env_path):
        return
    try:
        with open(env_path, 'r', encoding='utf-8') as f:
            for raw_line in f:
                line = raw_line.strip()
                if not line or line.startswith('#') or '=' not in line:
                    continue
                key, val = line.split('=', 1)
                key = key.strip()
                val = val.strip().strip('"').strip("'")
                if key:
                    os.environ.setdefault(key, val)
    except Exception:
        pass


_BASE_DIR = os.path.dirname(__file__)
_load_dotenv_file(os.path.join(os.path.dirname(_BASE_DIR), '.env'))
_load_dotenv_file(os.path.join(_BASE_DIR, '.env'))

_RAW_DB_URL = (
    os.environ.get('DATABASE_URL')
    or os.environ.get('POSTGRES_URL')
    or os.environ.get('POSTGRES_PRISMA_URL')
    or ''
).strip()
if _RAW_DB_URL.startswith('postgres://'):
    _RAW_DB_URL = 'postgresql://' + _RAW_DB_URL[len('postgres://'):]

DATABASE_URL = _RAW_DB_URL
PG_DRIVER = None
psycopg2 = None
psycopg2_extras = None
psycopg = None
psycopg_dict_row = None

if DATABASE_URL.startswith('postgresql://'):
    try:
        import psycopg2 as _pg2
        import psycopg2.extras as _pg2_extras
        psycopg2 = _pg2
        psycopg2_extras = _pg2_extras
        PG_DRIVER = 'psycopg2'
    except ImportError:
        try:
            import psycopg as _pg3
            from psycopg.rows import dict_row as _pg3_dict_row
            psycopg = _pg3
            psycopg_dict_row = _pg3_dict_row
            PG_DRIVER = 'psycopg'
        except ImportError:
            PG_DRIVER = None

USE_POSTGRES = bool(DATABASE_URL.startswith('postgresql://') and PG_DRIVER)

DB_FILE = os.environ.get('DATABASE_FILE', os.path.join(_BASE_DIR, 'database.db'))
if os.path.exists('/data'):
    DB_FILE = '/data/database.db'


def get_db():
    if USE_POSTGRES:
        if PG_DRIVER == 'psycopg2':
            return psycopg2.connect(DATABASE_URL, cursor_factory=psycopg2_extras.RealDictCursor)
        return psycopg.connect(DATABASE_URL, row_factory=psycopg_dict_row)
    conn = sqlite3.connect(DB_FILE)
    conn.row_factory = sqlite3.Row
    return conn


def q(sql):
    """Translates SQLite `?` placeholders to PostgreSQL `%s` when USE_POSTGRES is True."""
    return sql.replace('?', '%s') if USE_POSTGRES else sql


def is_unique_violation(exc):
    if isinstance(exc, sqlite3.IntegrityError):
        return True
    if getattr(exc, 'pgcode', None) == '23505':
        return True
    if psycopg2 is not None and isinstance(exc, psycopg2.IntegrityError):
        return True
    if psycopg is not None and isinstance(exc, psycopg.IntegrityError):
        return True
    return 'unique' in str(exc).lower() or 'duplicate key' in str(exc).lower()


def hash_password(raw):
    text = (raw or '').strip()
    if not text:
        return ''
    if text.startswith('pbkdf2_sha256$'):
        return text
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac('sha256', text.encode('utf-8'), salt.encode('utf-8'), 100000).hex()
    return f'pbkdf2_sha256${salt}${digest}'


def verify_password(raw, stored):
    candidate = (raw or '').strip()
    saved = (stored or '').strip()
    if not saved:
        return False
    if saved.startswith('pbkdf2_sha256$'):
        parts = saved.split('$')
        if len(parts) != 3:
            return False
        _, salt, expected_hex = parts
        actual_hex = hashlib.pbkdf2_hmac('sha256', candidate.encode('utf-8'), salt.encode('utf-8'), 100000).hex()
        return hmac.compare_digest(actual_hex, expected_hex)
    return hmac.compare_digest(candidate, saved)


def init_db():
    conn = get_db()
    cursor = conn.cursor()

    if USE_POSTGRES:
        ddl_statements = [
            '''
            CREATE TABLE IF NOT EXISTS users (
                id TEXT PRIMARY KEY,
                username TEXT UNIQUE NOT NULL,
                password_hash TEXT NOT NULL,
                email TEXT,
                created_at_ts TIMESTAMPTZ DEFAULT NOW()
            )
            ''',
            '''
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
            )
            ''',
            '''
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
            )
            ''',
            '''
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
            )
            ''',
            'CREATE INDEX IF NOT EXISTS idx_items_user_id ON items (user_id)',
            'CREATE INDEX IF NOT EXISTS idx_items_timestamp ON items (timestamp DESC)',
            'CREATE INDEX IF NOT EXISTS idx_claims_item_id ON claims (item_id)',
            'CREATE INDEX IF NOT EXISTS idx_claims_requested_at ON claims (requested_at DESC)',
            'CREATE INDEX IF NOT EXISTS idx_chat_messages_room_created ON chat_messages (room_id, created_at ASC)',
        ]
        for stmt in ddl_statements:
            cursor.execute(stmt)

        for col_def in [
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS title TEXT",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS description TEXT DEFAULT ''",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS type TEXT DEFAULT 'found'",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'registered'",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS category TEXT DEFAULT '기타'",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION DEFAULT 36.3504",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION DEFAULT 127.3845",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS user_name TEXT DEFAULT '사용자'",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS custody_type TEXT DEFAULT 'finder'",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS custody_location TEXT DEFAULT ''",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS verification_question TEXT DEFAULT ''",
            "ALTER TABLE items ADD COLUMN IF NOT EXISTS locker_deposit_code TEXT DEFAULT ''",
        ]:
            cursor.execute(col_def)
    else:
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS users (
                id TEXT PRIMARY KEY,
                username TEXT UNIQUE NOT NULL,
                password_hash TEXT NOT NULL,
                email TEXT
            )
        ''')
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS items (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                user_name TEXT,
                name TEXT NOT NULL,
                title TEXT,
                description TEXT,
                type TEXT DEFAULT 'found',
                status TEXT DEFAULT 'registered',
                category TEXT,
                area_id INTEGER,
                area_name TEXT,
                latitude REAL,
                longitude REAL,
                timestamp INTEGER,
                photo_uri TEXT,
                is_favorite INTEGER DEFAULT 0,
                custody_type TEXT DEFAULT 'finder',
                custody_location TEXT,
                verification_question TEXT,
                locker_deposit_code TEXT
            )
        ''')
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS claims (
                id TEXT PRIMARY KEY,
                item_id TEXT NOT NULL,
                item_title TEXT,
                requester_id TEXT,
                requester_name TEXT,
                keeper_id TEXT,
                reason TEXT,
                secret_feature_answer TEXT,
                status TEXT DEFAULT 'pending',
                requested_at INTEGER,
                return_code TEXT,
                handoff_mode TEXT,
                meeting_place TEXT,
                meeting_schedule TEXT
            )
        ''')
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS chat_messages (
                id TEXT PRIMARY KEY,
                room_id TEXT NOT NULL,
                item_id TEXT,
                sender_id TEXT,
                sender_name TEXT,
                text TEXT,
                created_at INTEGER,
                handoff_mode TEXT,
                meeting_place TEXT,
                meeting_schedule TEXT,
                locker_pin TEXT
            )
        ''')
        for col_def in [
            "ALTER TABLE items ADD COLUMN title TEXT",
            "ALTER TABLE items ADD COLUMN description TEXT",
            "ALTER TABLE items ADD COLUMN type TEXT DEFAULT 'found'",
            "ALTER TABLE items ADD COLUMN status TEXT DEFAULT 'registered'",
            "ALTER TABLE items ADD COLUMN category TEXT",
            "ALTER TABLE items ADD COLUMN latitude REAL DEFAULT 36.3504",
            "ALTER TABLE items ADD COLUMN longitude REAL DEFAULT 127.3845",
            "ALTER TABLE items ADD COLUMN user_name TEXT",
            "ALTER TABLE items ADD COLUMN custody_type TEXT DEFAULT 'finder'",
            "ALTER TABLE items ADD COLUMN custody_location TEXT",
            "ALTER TABLE items ADD COLUMN verification_question TEXT",
            "ALTER TABLE items ADD COLUMN locker_deposit_code TEXT",
        ]:
            try:
                cursor.execute(col_def)
            except sqlite3.OperationalError:
                pass

    cursor.execute("DELETE FROM items WHERE photo_uri LIKE '%picsum.photos%' OR name = '1' OR photo_uri LIKE 'file:///fake%'")
    conn.commit()
    conn.close()


def _upsert_item_row(cursor, params):
    if USE_POSTGRES:
        cursor.execute(
            '''INSERT INTO items
               (id, user_id, user_name, name, title, description, type, status, category, area_id, area_name,
                latitude, longitude, timestamp, photo_uri, is_favorite, custody_type, custody_location,
                verification_question, locker_deposit_code)
               VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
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
                 locker_deposit_code = EXCLUDED.locker_deposit_code''',
            params,
        )
    else:
        cursor.execute(
            '''INSERT OR REPLACE INTO items
               (id, user_id, user_name, name, title, description, type, status, category, area_id, area_name,
                latitude, longitude, timestamp, photo_uri, is_favorite, custody_type, custody_location,
                verification_question, locker_deposit_code)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
            params,
        )


def _row_to_item_dict(r):
    item_name = (r.get('name') if isinstance(r, dict) else r['name']) or ''
    raw_title = r.get('title') if isinstance(r, dict) else (r['title'] if 'title' in r.keys() else None)
    item_title = raw_title or item_name
    photo = (r.get('photo_uri') if isinstance(r, dict) else (r['photo_uri'] if 'photo_uri' in r.keys() else None)) or ''
    lat = r.get('latitude') if isinstance(r, dict) else (r['latitude'] if 'latitude' in r.keys() else None)
    lng = r.get('longitude') if isinstance(r, dict) else (r['longitude'] if 'longitude' in r.keys() else None)
    ts = r.get('timestamp') if isinstance(r, dict) else (r['timestamp'] if 'timestamp' in r.keys() else 0)
    area_id = r.get('area_id') if isinstance(r, dict) else (r['area_id'] if 'area_id' in r.keys() else 0)
    fav = r.get('is_favorite') if isinstance(r, dict) else (r['is_favorite'] if 'is_favorite' in r.keys() else 0)

    def _get(key, default=''):
        if isinstance(r, dict):
            return r.get(key) if r.get(key) is not None else default
        return (r[key] if key in r.keys() and r[key] is not None else default)

    return {
        'id': r['id'],
        'userId': r['user_id'],
        'userName': _get('user_name', '사용자') or '사용자',
        'name': item_name or item_title,
        'title': item_title or item_name,
        'description': _get('description', ''),
        'type': _get('type', 'found') or 'found',
        'status': _get('status', 'registered') or 'registered',
        'category': _get('category', '기타') or '기타',
        'areaId': int(area_id or 0),
        'areaName': _get('area_name', ''),
        'latitude': float(lat if lat is not None else 36.3504),
        'longitude': float(lng if lng is not None else 127.3845),
        'timestamp': int(ts or 0),
        'photoUri': photo,
        'imageUrl': photo,
        'isFavorite': int(fav or 0) == 1,
        'custodyType': _get('custody_type', 'finder') or 'finder',
        'custodyLocation': _get('custody_location', ''),
        'verificationQuestion': _get('verification_question', ''),
        'lockerDepositCode': _get('locker_deposit_code', ''),
    }


@app.route('/health', methods=['GET'])
def health():
    return jsonify({
        'status': 'ok',
        'db': 'postgresql' if USE_POSTGRES else 'sqlite',
        'message': f"Findy DB Server is running ({'PostgreSQL' if USE_POSTGRES else 'SQLite'})",
    })


@app.route('/register', methods=['POST'])
def register():
    data = request.json
    if not data:
        return jsonify({'success': False, 'message': 'Missing body'}), 400

    user_id = data.get('id')
    username = data.get('username')
    password_hash = data.get('passwordHash') or data.get('password')
    email = data.get('email')

    if not username or not password_hash:
        return jsonify({'success': False, 'message': 'Missing username or password'}), 400

    if not user_id:
        user_id = f"user-{int(time.time()*1000)}"

    conn = get_db()
    cursor = conn.cursor()
    try:
        hashed_pw = hash_password(password_hash)
        cursor.execute(
            q('INSERT INTO users (id, username, password_hash, email) VALUES (?, ?, ?, ?)'),
            (user_id, username, hashed_pw, email),
        )
        conn.commit()
        return jsonify({
            'success': True,
            'user': {'id': user_id, 'username': username, 'email': email},
        })
    except Exception as e:
        conn.rollback()
        if is_unique_violation(e):
            return jsonify({'success': False, 'message': '이미 존재하는 아이디(Username)입니다.'}), 400
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        conn.close()


@app.route('/login', methods=['POST'])
def login():
    data = request.json
    if not data:
        return jsonify({'success': False, 'message': 'Missing body'}), 400

    username = data.get('username')
    password_hash = data.get('passwordHash') or data.get('password')

    conn = get_db()
    cursor = conn.cursor()
    cursor.execute(
        q('SELECT * FROM users WHERE (username = ? OR email = ?)'),
        (username, username),
    )
    user = cursor.fetchone()
    conn.close()

    if user and verify_password(password_hash, user['password_hash']):
        return jsonify({
            'success': True,
            'user': {
                'id': user['id'],
                'username': user['username'],
                'email': user['email'] or user['username'],
            },
        })
    return jsonify({'success': False, 'message': '아이디 또는 비밀번호가 일치하지 않습니다.'}), 401


@app.route('/users/<user_id>', methods=['DELETE'])
def delete_user(user_id):
    conn = get_db()
    cursor = conn.cursor()
    try:
        cursor.execute(q('DELETE FROM chat_messages WHERE sender_id = ?'), (user_id,))
        cursor.execute(q('DELETE FROM claims WHERE requester_id = ?'), (user_id,))
        cursor.execute(q('DELETE FROM items WHERE user_id = ?'), (user_id,))
        cursor.execute(q('DELETE FROM users WHERE id = ?'), (user_id,))
        conn.commit()
        return jsonify({'success': True, 'deletedUserId': user_id})
    except Exception as e:
        conn.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        conn.close()


@app.route('/items', methods=['GET'])
def get_items():
    user_id = request.args.get('userId')

    conn = get_db()
    cursor = conn.cursor()
    if user_id:
        cursor.execute(q('SELECT * FROM items WHERE user_id = ? ORDER BY timestamp DESC'), (user_id,))
    else:
        cursor.execute('SELECT * FROM items ORDER BY timestamp DESC')
    rows = cursor.fetchall()
    conn.close()

    return jsonify([_row_to_item_dict(r) for r in rows])


@app.route('/items', methods=['POST'])
def create_item():
    data = request.json
    if not data:
        return jsonify({'success': False, 'message': 'Missing body'}), 400

    conn = get_db()
    cursor = conn.cursor()
    try:
        item_id = data.get('id') or f"item-{int(time.time()*1000)}"
        user_id = data.get('userId') or 'user-anonymous'
        user_name = data.get('userName') or '사용자'
        name = data.get('name') or data.get('title') or '물품'
        title = data.get('title') or name
        description = data.get('description') or ''
        item_type = data.get('type') or 'found'
        status = data.get('status') or 'registered'
        category = data.get('category') or '기타'
        area_id = int(data.get('areaId') or 0)
        area_name = data.get('areaName') or data.get('locationName') or ''
        latitude = float(data.get('latitude') if data.get('latitude') is not None else 36.3504)
        longitude = float(data.get('longitude') if data.get('longitude') is not None else 127.3845)
        timestamp = int(data.get('timestamp') or int(time.time() * 1000))
        photo_uri = data.get('photoUri') or data.get('imageUrl') or ''
        is_favorite = 1 if data.get('isFavorite') else 0
        custody_type = data.get('custodyType') or 'finder'
        custody_location = data.get('custodyLocation') or ''
        verification_question = data.get('verificationQuestion') or ''
        locker_deposit_code = data.get('lockerDepositCode') or ''

        _upsert_item_row(
            cursor,
            (
                item_id, user_id, user_name, name, title, description, item_type, status,
                category, area_id, area_name, latitude, longitude, timestamp,
                photo_uri, is_favorite, custody_type, custody_location,
                verification_question, locker_deposit_code,
            ),
        )
        conn.commit()
        return jsonify({'success': True, 'id': item_id})
    except Exception as e:
        conn.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        conn.close()


@app.route('/items/sync', methods=['POST'])
def sync_items():
    data = request.json
    if not data:
        return jsonify({'success': False, 'message': 'Missing body'}), 400

    user_id = data.get('userId')
    item_list = data.get('items', [])

    if not user_id:
        return jsonify({'success': False, 'message': 'Missing userId'}), 400

    conn = get_db()
    cursor = conn.cursor()
    try:
        cursor.execute(q('DELETE FROM items WHERE user_id = ?'), (user_id,))
        for item in item_list:
            name = item.get('name') or item.get('title') or '물품'
            title = item.get('title') or name
            photo_uri = item.get('photoUri') or item.get('imageUrl') or ''
            area_name = item.get('areaName') or item.get('locationName') or ''
            _upsert_item_row(
                cursor,
                (
                    item.get('id') or f"item-{int(time.time()*1000)}",
                    user_id,
                    item.get('userName', '사용자'),
                    name,
                    title,
                    item.get('description', ''),
                    item.get('type', 'found'),
                    item.get('status', 'registered'),
                    item.get('category', '기타'),
                    int(item.get('areaId') or 0),
                    area_name,
                    float(item.get('latitude', 36.3504)),
                    float(item.get('longitude', 127.3845)),
                    int(item.get('timestamp') or int(time.time() * 1000)),
                    photo_uri,
                    1 if item.get('isFavorite') else 0,
                    item.get('custodyType', 'finder'),
                    item.get('custodyLocation', ''),
                    item.get('verificationQuestion', ''),
                    item.get('lockerDepositCode', ''),
                ),
            )
        conn.commit()
        return jsonify({'success': True})
    except Exception as e:
        conn.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        conn.close()


@app.route('/claims', methods=['GET', 'POST'])
def handle_claims():
    conn = get_db()
    cursor = conn.cursor()
    if request.method == 'GET':
        cursor.execute('SELECT * FROM claims ORDER BY requested_at DESC')
        rows = cursor.fetchall()
        conn.close()
        return jsonify([
            {
                'id': r['id'],
                'itemId': r['item_id'],
                'itemTitle': r['item_title'] or '',
                'requesterId': r['requester_id'] or '',
                'requesterName': r['requester_name'] or '',
                'keeperId': r['keeper_id'] or '',
                'reason': r['reason'] or '',
                'secretFeatureAnswer': r['secret_feature_answer'] or '',
                'status': r['status'] or 'pending',
                'requestedAt': int(r['requested_at'] or 0),
                'returnCode': r['return_code'] or '',
                'handoffMode': r['handoff_mode'] or '',
                'meetingPlace': r['meeting_place'] or '',
                'meetingSchedule': r['meeting_schedule'] or '',
            }
            for r in rows
        ])

    data = request.json or {}
    try:
        claim_id = data.get('id') or f"claim-{int(time.time()*1000)}"
        params = (
            claim_id,
            data.get('itemId', ''),
            data.get('itemTitle', ''),
            data.get('requesterId', ''),
            data.get('requesterName', ''),
            data.get('keeperId', ''),
            data.get('reason', ''),
            data.get('secretFeatureAnswer', ''),
            data.get('status', 'pending'),
            int(data.get('requestedAt') or int(time.time() * 1000)),
            data.get('returnCode', ''),
            data.get('handoffMode', ''),
            data.get('meetingPlace', ''),
            data.get('meetingSchedule', ''),
        )
        if USE_POSTGRES:
            cursor.execute(
                '''INSERT INTO claims
                   (id, item_id, item_title, requester_id, requester_name, keeper_id, reason, secret_feature_answer,
                    status, requested_at, return_code, handoff_mode, meeting_place, meeting_schedule)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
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
                     meeting_schedule = EXCLUDED.meeting_schedule''',
                params,
            )
        else:
            cursor.execute(
                '''INSERT OR REPLACE INTO claims
                   (id, item_id, item_title, requester_id, requester_name, keeper_id, reason, secret_feature_answer,
                    status, requested_at, return_code, handoff_mode, meeting_place, meeting_schedule)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
                params,
            )
        conn.commit()
        return jsonify({'success': True, 'id': claim_id})
    except Exception as e:
        conn.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        conn.close()


@app.route('/chats/<room_id>', methods=['GET', 'POST'])
def handle_chats(room_id):
    conn = get_db()
    cursor = conn.cursor()
    if request.method == 'GET':
        cursor.execute(
            q('SELECT * FROM chat_messages WHERE room_id = ? ORDER BY created_at ASC'),
            (room_id,),
        )
        rows = cursor.fetchall()
        conn.close()
        return jsonify([
            {
                'id': r['id'],
                'roomId': r['room_id'],
                'itemId': r['item_id'] or '',
                'senderId': r['sender_id'] or '',
                'senderName': r['sender_name'] or '',
                'text': r['text'] or '',
                'createdAt': int(r['created_at'] or 0),
                'handoffMode': r['handoff_mode'] or '',
                'meetingPlace': r['meeting_place'] or '',
                'meetingSchedule': r['meeting_schedule'] or '',
                'lockerPin': r['locker_pin'] or '',
            }
            for r in rows
        ])

    data = request.json or {}
    try:
        msg_id = data.get('id') or f"msg-{int(time.time()*1000)}"
        params = (
            msg_id,
            room_id,
            data.get('itemId', ''),
            data.get('senderId', ''),
            data.get('senderName', ''),
            data.get('text', ''),
            int(data.get('createdAt') or int(time.time() * 1000)),
            data.get('handoffMode', ''),
            data.get('meetingPlace', ''),
            data.get('meetingSchedule', ''),
            data.get('lockerPin', ''),
        )
        if USE_POSTGRES:
            cursor.execute(
                '''INSERT INTO chat_messages
                   (id, room_id, item_id, sender_id, sender_name, text, created_at, handoff_mode, meeting_place, meeting_schedule, locker_pin)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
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
                     locker_pin = EXCLUDED.locker_pin''',
                params,
            )
        else:
            cursor.execute(
                '''INSERT OR REPLACE INTO chat_messages
                   (id, room_id, item_id, sender_id, sender_name, text, created_at, handoff_mode, meeting_place, meeting_schedule, locker_pin)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
                params,
            )
        conn.commit()
        return jsonify({'success': True, 'id': msg_id})
    except Exception as e:
        conn.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        conn.close()


@app.route('/admin', methods=['GET'])
def admin_dashboard():
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute('SELECT id, username, password_hash, email FROM users')
    users = cursor.fetchall()

    cursor.execute('SELECT * FROM items ORDER BY timestamp DESC')
    items = cursor.fetchall()

    cursor.execute('SELECT * FROM claims ORDER BY requested_at DESC')
    claims = cursor.fetchall()
    conn.close()

    db_engine_label = 'PostgreSQL' if USE_POSTGRES else 'SQLite (database.db)'

    html = '''
    <!DOCTYPE html>
    <html lang="ko">
    <head>
        <meta charset="UTF-8">
        <title>Findy AI Database Viewer</title>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
            body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background: #0f172a; color: #e2e8f0; margin: 0; padding: 30px; }
            .container { max-width: 1200px; margin: 0 auto; }
            h1 { color: #38bdf8; text-align: center; margin-bottom: 8px; font-weight: 700; }
            .subtitle { text-align: center; color: #94a3b8; margin-bottom: 30px; font-size: 14px; }
            .engine-pill { display: inline-block; background: {{ '#0ea5e9' if use_pg else '#475569' }}; color: white; padding: 3px 10px; border-radius: 9999px; font-size: 12px; font-weight: 700; margin-left: 6px; }
            h2 { color: #818cf8; margin-top: 40px; margin-bottom: 16px; font-size: 20px; border-bottom: 1px solid #334155; padding-bottom: 8px; }
            table { width: 100%; border-collapse: collapse; background: #1e293b; border-radius: 12px; overflow: hidden; box-shadow: 0 10px 15px -3px rgba(0, 0, 0, 0.5); margin-bottom: 24px; }
            th, td { padding: 14px 18px; text-align: left; font-size: 14px; }
            th { background: #0ea5e9; color: white; text-transform: uppercase; font-size: 13px; letter-spacing: 0.05em; }
            tr:nth-child(even) { background: #0f172a; }
            tr:hover { background: #334155; }
            td { border-bottom: 1px solid #334155; }
            .badge { background: #10b981; color: white; padding: 4px 10px; border-radius: 9999px; font-size: 11px; font-weight: bold; }
            .badge-lost { background: #ef4444; color: white; padding: 4px 10px; border-radius: 9999px; font-size: 11px; font-weight: bold; }
            .badge-found { background: #22c55e; color: white; padding: 4px 10px; border-radius: 9999px; font-size: 11px; font-weight: bold; }
            .refresh-btn { display: inline-block; background: #38bdf8; color: #0f172a; padding: 8px 18px; border-radius: 8px; font-weight: bold; text-decoration: none; margin-bottom: 20px; }
            .refresh-btn:hover { background: #0284c7; color: white; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>🛡️ Findy Database Viewer 🛡️</h1>
            <div class="subtitle">
                연동 데이터베이스 실시간 뷰어 <span class="engine-pill">{{ db_engine_label }}</span>
            </div>
            <a href="/admin" class="refresh-btn">🔄 데이터 새로고침</a>

            <h2>👤 가입된 회원 목록 (users 테이블 · {{ users|length }}건)</h2>
            <table>
                <thead>
                    <tr>
                        <th>DB 고유 ID</th>
                        <th>아이디 (Username)</th>
                        <th>비밀번호 (Password)</th>
                        <th>이메일</th>
                        <th>상태</th>
                    </tr>
                </thead>
                <tbody>
                    {% for user in users %}
                    <tr>
                        <td style="color: #94a3b8; font-family: monospace;">{{ user.id }}</td>
                        <td style="color: #38bdf8; font-weight: bold;">{{ user.username }}</td>
                        <td style="color: #f472b6;">{{ user.password_hash }}</td>
                        <td>{{ user.email }}</td>
                        <td><span class="badge">정상 가입</span></td>
                    </tr>
                    {% else %}
                    <tr>
                        <td colspan="5" style="text-align: center; color: #94a3b8;">아직 가입된 유저가 없습니다. 앱에서 회원가입을 진행해주세요!</td>
                    </tr>
                    {% endfor %}
                </tbody>
            </table>

            <h2>📦 등록된 분실물/습득물 목록 (items 테이블 · {{ items|length }}건)</h2>
            <table>
                <thead>
                    <tr>
                        <th>물품 ID</th>
                        <th>구분</th>
                        <th>물품명</th>
                        <th>습득/분실 위치</th>
                        <th>현재 보관 상태/장소</th>
                        <th>카테고리</th>
                        <th>등록 유저</th>
                    </tr>
                </thead>
                <tbody>
                    {% for item in items %}
                    <tr>
                        <td style="color: #94a3b8; font-family: monospace;">{{ item.id }}</td>
                        <td>
                            {% if item.type == 'lost' %}
                            <span class="badge-lost">분실</span>
                            {% else %}
                            <span class="badge-found">습득</span>
                            {% endif %}
                        </td>
                        <td style="color: #f8fafc; font-weight: bold;">{{ item.title or item.name }}</td>
                        <td style="color: #cbd5e1;">{{ item.area_name }}</td>
                        <td style="color: #38bdf8;">{{ item.custody_location or '미지정' }}</td>
                        <td>{{ item.category }}</td>
                        <td style="color: #94a3b8; font-family: monospace;">{{ item.user_name or item.user_id }}</td>
                    </tr>
                    {% else %}
                    <tr>
                        <td colspan="7" style="text-align: center; color: #94a3b8;">등록된 물품이 없습니다.</td>
                    </tr>
                    {% endfor %}
                </tbody>
            </table>

            <h2>🤝 수령 요청 / 매칭 목록 (claims 테이블 · {{ claims|length }}건)</h2>
            <table>
                <thead>
                    <tr>
                        <th>요청 ID</th>
                        <th>물품명</th>
                        <th>신청자</th>
                        <th>상태</th>
                        <th>인계 방식</th>
                        <th>약속 장소 / 일정</th>
                    </tr>
                </thead>
                <tbody>
                    {% for c in claims %}
                    <tr>
                        <td style="color: #94a3b8; font-family: monospace;">{{ c.id }}</td>
                        <td style="color: #f8fafc; font-weight: bold;">{{ c.item_title }}</td>
                        <td>{{ c.requester_name or c.requester_id }}</td>
                        <td><span class="badge">{{ c.status }}</span></td>
                        <td>{{ c.handoff_mode or '미정' }}</td>
                        <td>{{ c.meeting_place or '' }} {{ c.meeting_schedule or '' }}</td>
                    </tr>
                    {% else %}
                    <tr>
                        <td colspan="6" style="text-align: center; color: #94a3b8;">등록된 수령 요청이 없습니다.</td>
                    </tr>
                    {% endfor %}
                </tbody>
            </table>
        </div>
    </body>
    </html>
    '''
    return render_template_string(
        html,
        users=users,
        items=items,
        claims=claims,
        db_engine_label=db_engine_label,
        use_pg=USE_POSTGRES,
    )


if __name__ == '__main__':
    init_db()
    print("=" * 60)
    print(f"🚀 Findy 백엔드 Flask 서버 시작! (DB 엔진: {'PostgreSQL' if USE_POSTGRES else 'SQLite fallback'})")
    print("👉 관리자 대시보드 홈페이지: http://localhost:5000/admin")
    print("👉 API 엔드포인트: http://0.0.0.0:5000")
    print("=" * 60)
    app.run(host='0.0.0.0', port=5000, debug=False, use_reloader=False)
