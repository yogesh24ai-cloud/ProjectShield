import secrets
import os
from pathlib import Path

from itsdangerous import URLSafeTimedSerializer
from werkzeug.security import generate_password_hash, check_password_hash

from backend.database import get_connection, DATABASE_DIR


TOKEN_MAX_AGE = 24 * 60 * 60  # 24 hours


def get_secret_key():
    """Load or generate a private signing key for authentication tokens."""

    configured_secret = os.environ.get("PROJECTSHIELD_SECRET_KEY")
    if configured_secret:
        return configured_secret

    DATABASE_DIR.mkdir(parents=True, exist_ok=True)
    secret_file = DATABASE_DIR / "secret_key.txt"

    if secret_file.exists():
        return secret_file.read_text(encoding="utf-8").strip()

    secret = secrets.token_hex(32)
    secret_file.write_text(secret, encoding="utf-8")

    try:
        secret_file.chmod(0o600)
    except OSError:
        pass

    return secret


def get_serializer():
    return URLSafeTimedSerializer(
        get_secret_key(),
        salt="projectshield-auth"
    )


def register_user(full_name, email, password):
    """Create a user account with a securely hashed password."""

    password_hash = generate_password_hash(password)

    connection = get_connection()

    try:
        cursor = connection.execute(
            """
            INSERT INTO users (full_name, email, password_hash)
            VALUES (?, ?, ?)
            """,
            (full_name, email, password_hash)
        )

        user_id = cursor.lastrowid
        connection.commit()

        return {
            "id": user_id,
            "full_name": full_name,
            "email": email
        }

    finally:
        connection.close()


def authenticate_user(email, password):
    """Verify a user's email and password."""

    connection = get_connection()

    try:
        user = connection.execute(
            """
            SELECT id, full_name, email, password_hash
            FROM users
            WHERE email = ?
            """,
            (email,)
        ).fetchone()

        if user is None:
            return None

        if not check_password_hash(user["password_hash"], password):
            return None

        return {
            "id": user["id"],
            "full_name": user["full_name"],
            "email": user["email"]
        }

    finally:
        connection.close()


def create_access_token(user_id):
    """Create a signed token for the logged-in user."""

    return get_serializer().dumps({
        "user_id": user_id
    })


def verify_access_token(token):
    """Verify a token and return its user ID."""

    return get_serializer().loads(
        token,
        max_age=TOKEN_MAX_AGE
    )
