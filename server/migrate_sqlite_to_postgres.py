"""Migrate existing local SQLite data (server/database.db) into PostgreSQL."""
import os
import sqlite3
import sys

BASE_DIR = os.path.dirname(__file__)
ROOT_DIR = os.path.dirname(BASE_DIR)


def _load_dotenv(path):
    if not os.path.exists(path):
        return
    with open(path, 'r', encoding='utf-8') as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#') or '=' not in line:
                continue
            k, v = line.split('=', 1)
            os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))


def main():
    _load_dotenv(os.path.join(ROOT_DIR, '.env'))
    _load_dotenv(os.path.join(BASE_DIR, '.env'))

    pg_url = ''
    if len(sys.argv) > 2 and sys.argv[1] == '--url':
        pg_url = sys.argv[2].strip()
    else:
        pg_url = (
            os.environ.get('DATABASE_URL')
            or os.environ.get('POSTGRES_URL')
            or os.environ.get('POSTGRES_PRISMA_URL')
            or ''
        ).strip()

    if pg_url.startswith('postgres://'):
        pg_url = 'postgresql://' + pg_url[len('postgres://'):]

    if not pg_url.startswith('postgresql://'):
        print('[ERROR] DATABASE_URL (postgresql://...) 환경 변수를 .env 또는 환경 변수에 설정해 주세요.')
        sys.exit(1)

    os.environ['DATABASE_URL'] = pg_url

    sqlite_path = os.environ.get('DATABASE_FILE', os.path.join(BASE_DIR, 'database.db'))
    if not os.path.exists(sqlite_path):
        print(f'[INFO] SQLite 파일({sqlite_path})이 없어 마이그레이션할 기존 데이터가 없습니다.')
        return

    try:
        import psycopg2
    except ImportError:
        print('[ERROR] psycopg2-binary 패키지가 필요합니다: pip install -r server/requirements.txt')
        sys.exit(1)

    schema_path = os.path.join(BASE_DIR, 'schema_postgres.sql')
    pg_conn = psycopg2.connect(pg_url)
    pg_cur = pg_conn.cursor()

    if os.path.exists(schema_path):
        with open(schema_path, 'r', encoding='utf-8') as sf:
            pg_cur.execute(sf.read())
        pg_conn.commit()

    sq_conn = sqlite3.connect(sqlite_path)
    sq_conn.row_factory = sqlite3.Row
    sq_cur = sq_conn.cursor()

    def sq_tables():
        rows = sq_cur.execute("SELECT name FROM sqlite_master WHERE type='table'").fetchall()
        return {r['name'] for r in rows}

    existing = sq_tables()
    counts = {'users': 0, 'items': 0, 'claims': 0, 'chat_messages': 0}

    if 'users' in existing:
        for r in sq_cur.execute('SELECT * FROM users').fetchall():
            pg_cur.execute(
                '''INSERT INTO users (id, username, password_hash, email)
                   VALUES (%s, %s, %s, %s)
                   ON CONFLICT (id) DO NOTHING''',
                (r['id'], r['username'], r['password_hash'], r['email']),
            )
            counts['users'] += 1

    if 'items' in existing:
        for r in sq_cur.execute('SELECT * FROM items').fetchall():
            keys = set(r.keys())
            pg_cur.execute(
                '''INSERT INTO items
                   (id, user_id, user_name, name, title, description, type, status, category,
                    area_id, area_name, latitude, longitude, timestamp, photo_uri, is_favorite,
                    custody_type, custody_location, verification_question, locker_deposit_code)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                   ON CONFLICT (id) DO NOTHING''',
                (
                    r['id'],
                    r['user_id'],
                    r['user_name'] if 'user_name' in keys else '사용자',
                    r['name'],
                    r['title'] if 'title' in keys else r['name'],
                    r['description'] if 'description' in keys else '',
                    r['type'] if 'type' in keys else 'found',
                    r['status'] if 'status' in keys else 'registered',
                    r['category'] if 'category' in keys else '기타',
                    int((r['area_id'] if 'area_id' in keys else 0) or 0),
                    r['area_name'] if 'area_name' in keys else '',
                    float((r['latitude'] if 'latitude' in keys and r['latitude'] is not None else 36.3504)),
                    float((r['longitude'] if 'longitude' in keys and r['longitude'] is not None else 127.3845)),
                    int((r['timestamp'] if 'timestamp' in keys else 0) or 0),
                    r['photo_uri'] if 'photo_uri' in keys else '',
                    int((r['is_favorite'] if 'is_favorite' in keys else 0) or 0),
                    r['custody_type'] if 'custody_type' in keys else 'finder',
                    r['custody_location'] if 'custody_location' in keys else '',
                    r['verification_question'] if 'verification_question' in keys else '',
                    r['locker_deposit_code'] if 'locker_deposit_code' in keys else '',
                ),
            )
            counts['items'] += 1

    if 'claims' in existing:
        for r in sq_cur.execute('SELECT * FROM claims').fetchall():
            keys = set(r.keys())
            pg_cur.execute(
                '''INSERT INTO claims
                   (id, item_id, item_title, requester_id, requester_name, keeper_id, reason,
                    secret_feature_answer, status, requested_at, return_code, handoff_mode,
                    meeting_place, meeting_schedule)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                   ON CONFLICT (id) DO NOTHING''',
                (
                    r['id'],
                    r['item_id'],
                    r['item_title'] if 'item_title' in keys else '',
                    r['requester_id'] if 'requester_id' in keys else '',
                    r['requester_name'] if 'requester_name' in keys else '',
                    r['keeper_id'] if 'keeper_id' in keys else '',
                    r['reason'] if 'reason' in keys else '',
                    r['secret_feature_answer'] if 'secret_feature_answer' in keys else '',
                    r['status'] if 'status' in keys else 'pending',
                    int((r['requested_at'] if 'requested_at' in keys else 0) or 0),
                    r['return_code'] if 'return_code' in keys else '',
                    r['handoff_mode'] if 'handoff_mode' in keys else '',
                    r['meeting_place'] if 'meeting_place' in keys else '',
                    r['meeting_schedule'] if 'meeting_schedule' in keys else '',
                ),
            )
            counts['claims'] += 1

    if 'chat_messages' in existing:
        for r in sq_cur.execute('SELECT * FROM chat_messages').fetchall():
            keys = set(r.keys())
            pg_cur.execute(
                '''INSERT INTO chat_messages
                   (id, room_id, item_id, sender_id, sender_name, text, created_at,
                    handoff_mode, meeting_place, meeting_schedule, locker_pin)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                   ON CONFLICT (id) DO NOTHING''',
                (
                    r['id'],
                    r['room_id'],
                    r['item_id'] if 'item_id' in keys else '',
                    r['sender_id'] if 'sender_id' in keys else '',
                    r['sender_name'] if 'sender_name' in keys else '',
                    r['text'] if 'text' in keys else '',
                    int((r['created_at'] if 'created_at' in keys else 0) or 0),
                    r['handoff_mode'] if 'handoff_mode' in keys else '',
                    r['meeting_place'] if 'meeting_place' in keys else '',
                    r['meeting_schedule'] if 'meeting_schedule' in keys else '',
                    r['locker_pin'] if 'locker_pin' in keys else '',
                ),
            )
            counts['chat_messages'] += 1

    pg_conn.commit()
    sq_conn.close()
    pg_conn.close()

    print('✅ SQLite -> PostgreSQL 마이그레이션 완료:', counts)


if __name__ == '__main__':
    main()

