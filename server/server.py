from flask import Flask, request, jsonify, render_template_string
from flask_cors import CORS
import sqlite3
import os

app = Flask(__name__)
CORS(app)  # 앱 및 웹에서의 크로스 오리진 요청 허용

DB_FILE = os.environ.get('DATABASE_FILE', os.path.join(os.path.dirname(__file__), 'database.db'))
if os.path.exists('/data'):
    DB_FILE = '/data/database.db'


def get_db():
    conn = sqlite3.connect(DB_FILE)
    conn.row_factory = sqlite3.Row
    return conn


def init_db():
    conn = get_db()
    cursor = conn.cursor()
    # Users table
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS users (
            id TEXT PRIMARY KEY,
            username TEXT UNIQUE NOT NULL,
            password_hash TEXT NOT NULL,
            email TEXT
        )
    ''')
    # Items table (기존 호환 및 확장 칼럼 지원)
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
            locker_deposit_code TEXT,
            FOREIGN KEY (user_id) REFERENCES users (id)
        )
    ''')
    # Claims table (수령 요청 및 만남 약속)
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
    # Chat messages table (1:1 안심채팅)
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
    # 기존 테이블 마이그레이션 (새 컬럼 추가)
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
    # 무작위 테스트용 AI/더미 이미지(picsum 등) 정리
    cursor.execute("DELETE FROM items WHERE photo_uri LIKE '%picsum.photos%' OR name = '1' OR photo_uri LIKE 'file:///fake%'")
    conn.commit()
    conn.close()


@app.route('/health', methods=['GET'])
def health():
    return jsonify({'status': 'ok', 'message': 'Findy DB Server is running'})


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
        import time
        user_id = f"user-{int(time.time()*1000)}"

    conn = get_db()
    cursor = conn.cursor()
    try:
        cursor.execute(
            'INSERT INTO users (id, username, password_hash, email) VALUES (?, ?, ?, ?)',
            (user_id, username, password_hash, email),
        )
        conn.commit()
        return jsonify({
            'success': True,
            'user': {'id': user_id, 'username': username, 'email': email}
        })
    except sqlite3.IntegrityError:
        return jsonify({'success': False, 'message': '이미 존재하는 아이디(Username)입니다.'}), 400
    except Exception as e:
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
        'SELECT * FROM users WHERE (username = ? OR email = ?) AND password_hash = ?',
        (username, username, password_hash),
    )
    user = cursor.fetchone()
    conn.close()

    if user:
        return jsonify({
            'success': True,
            'user': {
                'id': user['id'],
                'username': user['username'],
                'email': user['email'] or user['username'],
            }
        })
    else:
        return jsonify({'success': False, 'message': '아이디 또는 비밀번호가 일치하지 않습니다.'}), 401


@app.route('/items', methods=['GET'])
def get_items():
    user_id = request.args.get('userId')

    conn = get_db()
    cursor = conn.cursor()
    if user_id:
        cursor.execute('SELECT * FROM items WHERE user_id = ? ORDER BY timestamp DESC', (user_id,))
    else:
        cursor.execute('SELECT * FROM items ORDER BY timestamp DESC')
    rows = cursor.fetchall()
    conn.close()

    items = []
    for r in rows:
        keys = r.keys()
        item_name = (r['name'] if 'name' in keys else None) or ''
        item_title = (r['title'] if 'title' in keys else None) or item_name
        items.append({
            'id': r['id'],
            'userId': r['user_id'],
            'userName': (r['user_name'] if 'user_name' in keys else None) or '사용자',
            'name': item_name or item_title,
            'title': item_title or item_name,
            'description': (r['description'] if 'description' in keys else None) or '',
            'type': (r['type'] if 'type' in keys else None) or 'found',
            'status': (r['status'] if 'status' in keys else None) or 'registered',
            'category': (r['category'] if 'category' in keys else None) or '기타',
            'areaId': r['area_id'] if 'area_id' in keys else 0,
            'areaName': (r['area_name'] if 'area_name' in keys else None) or '',
            'latitude': (r['latitude'] if 'latitude' in keys and r['latitude'] is not None else 36.3504),
            'longitude': (r['longitude'] if 'longitude' in keys and r['longitude'] is not None else 127.3845),
            'timestamp': r['timestamp'] if 'timestamp' in keys else 0,
            'photoUri': (r['photo_uri'] if 'photo_uri' in keys else None) or '',
            'imageUrl': (r['photo_uri'] if 'photo_uri' in keys else None) or '',
            'isFavorite': (r['is_favorite'] if 'is_favorite' in keys else 0) == 1,
            'custodyType': (r['custody_type'] if 'custody_type' in keys else None) or 'finder',
            'custodyLocation': (r['custody_location'] if 'custody_location' in keys else None) or '',
            'verificationQuestion': (r['verification_question'] if 'verification_question' in keys else None) or '',
            'lockerDepositCode': (r['locker_deposit_code'] if 'locker_deposit_code' in keys else None) or '',
        })
    return jsonify(items)


@app.route('/items', methods=['POST'])
def create_item():
    data = request.json
    if not data:
        return jsonify({'success': False, 'message': 'Missing body'}), 400

    conn = get_db()
    cursor = conn.cursor()
    try:
        import time
        item_id = data.get('id') or f"item-{int(time.time()*1000)}"
        user_id = data.get('userId') or 'user-anonymous'
        user_name = data.get('userName') or '사용자'
        name = data.get('name') or data.get('title') or '물품'
        title = data.get('title') or name
        description = data.get('description') or ''
        item_type = data.get('type') or 'found'
        status = data.get('status') or 'registered'
        category = data.get('category') or '기타'
        area_id = data.get('areaId') or 0
        area_name = data.get('areaName') or data.get('locationName') or ''
        latitude = data.get('latitude') or 36.3504
        longitude = data.get('longitude') or 127.3845
        timestamp = data.get('timestamp') or int(time.time() * 1000)
        photo_uri = data.get('photoUri') or data.get('imageUrl') or ''
        is_favorite = 1 if data.get('isFavorite') else 0
        custody_type = data.get('custodyType') or 'finder'
        custody_location = data.get('custodyLocation') or ''
        verification_question = data.get('verificationQuestion') or ''
        locker_deposit_code = data.get('lockerDepositCode') or ''

        cursor.execute(
            '''INSERT OR REPLACE INTO items 
               (id, user_id, user_name, name, title, description, type, status, category, area_id, area_name, latitude, longitude, timestamp, photo_uri, is_favorite, custody_type, custody_location, verification_question, locker_deposit_code)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
            (
                item_id, user_id, user_name, name, title, description, item_type, status,
                category, area_id, area_name, latitude, longitude, timestamp,
                photo_uri, is_favorite, custody_type, custody_location,
                verification_question, locker_deposit_code
            )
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
        cursor.execute('DELETE FROM items WHERE user_id = ?', (user_id,))
        for item in item_list:
            name = item.get('name') or item.get('title') or '물품'
            title = item.get('title') or name
            photo_uri = item.get('photoUri') or item.get('imageUrl') or ''
            area_name = item.get('areaName') or item.get('locationName') or ''
            cursor.execute(
                '''INSERT INTO items 
                   (id, user_id, user_name, name, title, description, type, status, category, area_id, area_name, latitude, longitude, timestamp, photo_uri, is_favorite, custody_type, custody_location, verification_question, locker_deposit_code) 
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
                (
                    item.get('id'),
                    user_id,
                    item.get('userName', '사용자'),
                    name,
                    title,
                    item.get('description', ''),
                    item.get('type', 'found'),
                    item.get('status', 'registered'),
                    item.get('category', '기타'),
                    item.get('areaId'),
                    area_name,
                    item.get('latitude', 36.3504),
                    item.get('longitude', 127.3845),
                    item.get('timestamp'),
                    photo_uri,
                    1 if item.get('isFavorite') else 0,
                    item.get('custodyType', 'finder'),
                    item.get('custodyLocation', ''),
                    item.get('verificationQuestion', ''),
                    item.get('lockerDepositCode', '')
                )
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
                'requestedAt': r['requested_at'] or 0,
                'returnCode': r['return_code'] or '',
                'handoffMode': r['handoff_mode'] or '',
                'meetingPlace': r['meeting_place'] or '',
                'meetingSchedule': r['meeting_schedule'] or '',
            }
            for r in rows
        ])

    data = request.json or {}
    try:
        import time
        claim_id = data.get('id') or f"claim-{int(time.time()*1000)}"
        cursor.execute(
            '''INSERT OR REPLACE INTO claims
               (id, item_id, item_title, requester_id, requester_name, keeper_id, reason, secret_feature_answer, status, requested_at, return_code, handoff_mode, meeting_place, meeting_schedule)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
            (
                claim_id,
                data.get('itemId', ''),
                data.get('itemTitle', ''),
                data.get('requesterId', ''),
                data.get('requesterName', ''),
                data.get('keeperId', ''),
                data.get('reason', ''),
                data.get('secretFeatureAnswer', ''),
                data.get('status', 'pending'),
                data.get('requestedAt') or int(time.time() * 1000),
                data.get('returnCode', ''),
                data.get('handoffMode', ''),
                data.get('meetingPlace', ''),
                data.get('meetingSchedule', ''),
            )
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
            'SELECT * FROM chat_messages WHERE room_id = ? ORDER BY created_at ASC',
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
                'createdAt': r['created_at'] or 0,
                'handoffMode': r['handoff_mode'] or '',
                'meetingPlace': r['meeting_place'] or '',
                'meetingSchedule': r['meeting_schedule'] or '',
                'lockerPin': r['locker_pin'] or '',
            }
            for r in rows
        ])

    data = request.json or {}
    try:
        import time
        msg_id = data.get('id') or f"msg-{int(time.time()*1000)}"
        cursor.execute(
            '''INSERT OR REPLACE INTO chat_messages
               (id, room_id, item_id, sender_id, sender_name, text, created_at, handoff_mode, meeting_place, meeting_schedule, locker_pin)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
            (
                msg_id,
                room_id,
                data.get('itemId', ''),
                data.get('senderId', ''),
                data.get('senderName', ''),
                data.get('text', ''),
                data.get('createdAt') or int(time.time() * 1000),
                data.get('handoffMode', ''),
                data.get('meetingPlace', ''),
                data.get('meetingSchedule', ''),
                data.get('lockerPin', ''),
            )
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
    conn.close()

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
            <div class="subtitle">연동된 SQLite 데이터베이스(database.db) 실시간 뷰어 홈페이지</div>
            <a href="/admin" class="refresh-btn">🔄 데이터 새로고침</a>

            <h2>👤 가입된 회원 목록 (users 테이블)</h2>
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

            <h2>📦 등록된 분실물/습득물 목록 (items 테이블)</h2>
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
        </div>
    </body>
    </html>
    '''
    return render_template_string(html, users=users, items=items)


if __name__ == '__main__':
    init_db()
    print("=" * 60)
    print("🚀 Findy 백엔드 Flask 서버가 시작되었습니다!")
    print("👉 관리자 대시보드 홈페이지: http://localhost:5000/admin")
    print("👉 API 엔드포인트: http://0.0.0.0:5000")
    print("=" * 60)
    app.run(host='0.0.0.0', port=5000, debug=False, use_reloader=False)
