from flask import Flask, request, jsonify
import psycopg2
from psycopg2.extras import RealDictCursor
import redis
import threading
import time
from datetime import datetime

app = Flask(__name__)

try:
    conn = psycopg2.connect(
        database='videos',
        user='postgres',
        password='Thamizh@123',
        host='localhost',
        port=5432
    )
    cursor = conn.cursor(cursor_factory=RealDictCursor)
except Exception as e:
    print(f"Database connection failed: {e}")
    exit(1)


try:
    r = redis.Redis(host='localhost', port=6379, db=0)
    STREAM_KEY = "login_stream"
except Exception as e:
    print(f"Redis connection failed: {e}")
    exit(1)


last_id = '0-0'
user_events = {} 

def read_stream():
    global last_id, user_events
    while True:
        try:
            entries = r.xread({STREAM_KEY: last_id}, block=5000, count=10)
            if entries:
                for stream, messages in entries:
                    for message_id, message_data in messages:
                        last_id = message_id
                        user_id = int(message_data[b'user_id'])
                        status = message_data[b'status'].decode()
                        timestamp = message_data[b'timestamp'].decode()

                        # Store latest login
                        user_events[user_id] = {"status": status, "timestamp": timestamp}

                        # Delete processed event from Redis
                        r.xdel(STREAM_KEY, message_id)
                        print(f"Processed login and deleted from Redis: user_id={user_id} at {timestamp}")
        except Exception as e:
            print(f"Error reading Redis stream: {e}")
        time.sleep(1)


threading.Thread(target=read_stream, daemon=True).start()


@app.route('/all_videos', methods=['GET'])
def get_all_videos():
    try:
     
        cursor.execute("SELECT  video_url FROM normal_videos ORDER BY uploaded_at DESC")
        normal_videos = cursor.fetchall()

       
        cursor.execute("SELECT video_url FROM premium_videos ORDER BY uploaded_at DESC")
        premium_videos = cursor.fetchall()

        
        return jsonify({
            "normal_videos": normal_videos,
            "premium_videos": premium_videos
        }), 200

    except Exception as e:
        return jsonify({"message": f"Error fetching videos: {str(e)}"}), 500


@app.route('/watch_video', methods=['POST'])
def watch_video():
    data = request.json
    video_id = data.get('video_id')
    video_type = data.get('video_type','normal')

    if not video_id:
        return jsonify({"message": "video_id is required"}), 400

    if not user_events:
        return jsonify({"message": "No user has logged in yet"}), 404

    latest_user_id = max(user_events.keys(), key=lambda k: user_events[k]['timestamp'])

    try:
        cursor.execute(
            "INSERT INTO user_videos(user_id, video_id, video_type) VALUES (%s,%s,%s)",
            (latest_user_id, video_id, video_type)
        )
        conn.commit()
        return jsonify({"message": "Video added to history", "user_id": latest_user_id}), 201
    except Exception as e:
        conn.rollback()
        return jsonify({"message": f"Error storing history: {str(e)}"}), 500

@app.route('/add_video', methods=['POST'])
def add_video():
    data = request.json
    title = data.get('title')
    video_url = data.get('video_url')
    video_type = data.get('video_type','normal')

    if not all([title, video_url]):
        return jsonify({"message": "title and video_url required"})

    if not user_events:
        return jsonify({"message": "No user has logged in yet"}), 404

    latest_user_id = max(user_events.keys(), key=lambda k: user_events[k]['timestamp'])
    table = 'normal_videos' if video_type=='normal' else 'premium_videos'

    try:
   
        cursor.execute(f"INSERT INTO {table} (title, video_url) VALUES (%s,%s) RETURNING video_id",
                       (title, video_url))
        video_id = cursor.fetchone()['video_id']

        cursor.execute("INSERT INTO user_added_videos(user_id, title, video_url, video_type) VALUES (%s,%s,%s,%s)",
                       (latest_user_id, title, video_url, video_type))
        conn.commit()
        return jsonify({"message": f"{video_type.capitalize()} video added", "video_id": video_id, "user_id": latest_user_id}), 201
    except Exception as e:
        conn.rollback()
        return jsonify({"message": f"Error adding video: {str(e)}"}), 500

@app.route('/dashboard', methods=['GET'])
def dashboard():
    if not user_events:
        return jsonify({"message": "No user has logged in yet"}), 404

    latest_user_id = max(user_events.keys(), key=lambda k: user_events[k]['timestamp'])

    try:
       
        cursor.execute("""
            SELECT uv.video_id, uv.video_type,
                   COALESCE(nv.title, pv.title) AS title,
                   COALESCE(nv.video_url, pv.video_url) AS video_url,
                   uv.watched_at
            FROM user_videos uv
            LEFT JOIN normal_videos nv ON uv.video_id=nv.video_id AND uv.video_type='normal'
            LEFT JOIN premium_videos pv ON uv.video_id=pv.video_id AND uv.video_type='premium'
            WHERE uv.user_id=%s
            ORDER BY uv.watched_at DESC
        """, (latest_user_id,))
        history = cursor.fetchall()

        
        cursor.execute("""
            SELECT title, video_url, video_type, uploaded_at
            FROM user_added_videos
            WHERE user_id=%s
            ORDER BY uploaded_at DESC
        """, (latest_user_id,))
        your_videos = cursor.fetchall()

        return jsonify({
            "user_id": latest_user_id,
            "watched_history": history,
            "your_videos": your_videos
        })

    except Exception as e:
        return jsonify({"message": f"Error fetching dashboard: {str(e)}"})

if __name__ == "__main__":
    app.run(port=6001, debug=True)
