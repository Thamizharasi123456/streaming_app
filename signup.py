from flask import Flask, request, jsonify
import psycopg2
from psycopg2.extras import RealDictCursor
import redis
import threading
from datetime import datetime
import time
import uuid
from flask_cors import CORS
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

app = Flask(__name__)
CORS(app)
try:
    conn = psycopg2.connect(
        database='streamcustomers',
        user='postgres',
        password='Thamizh@123',
        host='localhost',
        port=5432
    )
    cursor = conn.cursor(cursor_factory=RealDictCursor)
   
except Exception as e:
    print(f" Database connection failed: {e}")
    exit(1)


try:
    r = redis.Redis(host='localhost', port=6379, db=0)
    STREAM_KEY = "login_stream"       
    ACK_STREAM = "login_ack_stream"   
    ACK_GROUP = "login_ack_group"
   
    try:
        r.xgroup_create(ACK_STREAM, ACK_GROUP, id='0-0', mkstream=True)
    except redis.exceptions.ResponseError as e:
        if "BUSYGROUP" in str(e):
            pass
        else:
            raise e
    print("Connected to Redis")
except Exception as e:
    print(f" Redis connection failed: {e}")
    exit(1)


@app.route('/register', methods=['POST'])
def register():
    data = request.json
    username = data.get('username')
  
    email = data.get('email')
    phone_number = data.get('phone_number')
    password = data.get('password')
    confirm_password = data.get('confirm_password')

    if not all([username, email, phone_number, password, confirm_password]):
        return jsonify({"message": "All fields are required"})

    if password != confirm_password:
        return jsonify({"message": "Passwords do not match"})

    role = 'user'
    try:
        cursor.execute(
            """
            INSERT INTO users(username, email, phone_number, password)
            VALUES (%s, %s, %s, %s) RETURNING user_id
            """,
            (username, email, phone_number, password)
        )
        user_id = cursor.fetchone()['user_id']
        conn.commit()
        return jsonify({"message": "User registered successfully", "user_id": user_id}), 201
    except Exception as e:
        conn.rollback()
        return jsonify({"message": f"Registration failed: {str(e)}"}), 500

@app.route('/login', methods=['POST'])
def login():
    data = request.json
    email = data.get('email')
    password = data.get('password')

    if not email or not password:
        return jsonify({"message": "Email and password are required"}), 400

    try:
        cursor.execute(
            "SELECT * FROM users WHERE email=%s AND password=%s",
            (email, password)
        )
        user = cursor.fetchone()
    except Exception as e:
        return jsonify({"message": f"Database error: {str(e)}"}), 500

    if not user:
       
        return jsonify({"message": "Invalid credentials"}), 401

    try:
        r.xadd(STREAM_KEY, {
            "user_id": str(user['user_id']),
            "status": "success",
            "timestamp": datetime.utcnow().isoformat()
        })
        conn.commit()
        return jsonify({"message": "Login successful", "user_id": user['user_id']}), 200
    except Exception as e:
        return jsonify({"message": f"Redis or DB error: {str(e)}"}), 500

@app.route('/forgot-password', methods=['POST'])
def forgot_password():
    data = request.json
    email = data.get('email')

    if not email:
        return jsonify({"message": "Email is required"}), 400

    try:
       
        cursor.execute("SELECT user_id FROM users WHERE email=%s", (email,))
        user = cursor.fetchone()

        if not user:
            return jsonify({"message": "No account found with this email"}), 404

        reset_token = str(uuid.uuid4())
        r.setex(f"reset_token:{reset_token}", 900, user['user_id'])  
       
        reset_link = f"http://localhost:6000/reset-password/{reset_token}"


        sender_email = "email"
        sender_password = "app password" 
        subject = "Password Reset Request"
        body = f"""
        Hello,

        We received a request to reset your password.
        Click the link below to reset your password (valid for 15 minutes):

        {reset_link}

        If you didn’t request this, please ignore this email.
        """

        msg = MIMEMultipart()
        msg['From'] = sender_email
        msg['To'] = email
        msg['Subject'] = subject
        msg.attach(MIMEText(body, 'plain'))

        with smtplib.SMTP('smtp.gmail.com', 587) as server:
            server.starttls()
            server.login(sender_email, sender_password)
            server.send_message(msg)

        return jsonify({"message": f"Password reset link sent to {email}"}), 200

    except Exception as e:
        print("Error sending reset email:", e)
        return jsonify({"message": f"Error: {str(e)}"}), 500

@app.route('/reset-password', methods=['POST'])
def reset_password():
    data = request.json
    reset_token = data.get('reset_token')
    new_password = data.get('new_password')
    confirm_password = data.get('confirm_password')

    if not all([reset_token, new_password, confirm_password]):
        return jsonify({"message": "All fields are required"}), 400

    if new_password != confirm_password:
        return jsonify({"message": "Passwords do not match"}), 400

    try:
        # Verify token
        user_id = r.get(f"reset_token:{reset_token}")
        if not user_id:
            return jsonify({"message": "Invalid or expired reset token"}), 400

      
        cursor.execute("UPDATE users SET password=%s WHERE user_id=%s", (new_password, int(user_id)))
        conn.commit()

  
        r.delete(f"reset_token:{reset_token}")

        return jsonify({"message": "Password reset successful"}), 200

    except Exception as e:
        conn.rollback()
        return jsonify({"message": f"Error: {str(e)}"}), 500


if __name__ == "__main__":
    app.run(port=6000, debug=True)
