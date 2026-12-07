
from functools import wraps

from flask import Blueprint, request, jsonify, g
from itsdangerous import BadSignature, SignatureExpired

from backend.auth_service import (
    register_user,
    authenticate_user,
    create_access_token,
    verify_access_token,
)

from backend.database import get_connection


auth_bp = Blueprint("auth", __name__)


# =========================================================
# TOKEN AUTHENTICATION
# =========================================================

def token_required(function):
    """Protect an API endpoint using a Bearer token."""

    @wraps(function)
    def decorated(*args, **kwargs):

        authorization = request.headers.get("Authorization", "")

        if not authorization.startswith("Bearer "):
            return jsonify({
                "status": "error",
                "message": "Authentication token is required."
            }), 401

        token = authorization.split(" ", 1)[1].strip()

        if not token:
            return jsonify({
                "status": "error",
                "message": "Authentication token is empty."
            }), 401

        try:
            payload = verify_access_token(token)
            user_id = payload.get("user_id")

            if not isinstance(user_id, int):
                raise BadSignature("Invalid user ID")

        except (BadSignature, SignatureExpired, TypeError, AttributeError):
            return jsonify({
                "status": "error",
                "message": "Invalid or expired authentication token."
            }), 401

        connection = get_connection()

        try:
            user = connection.execute(
                """
                SELECT id, full_name, email
                FROM users
                WHERE id = ?
                """,
                (user_id,)
            ).fetchone()
        finally:
            connection.close()

        if user is None:
            return jsonify({
                "status": "error",
                "message": "User account not found."
            }), 401

        g.current_user = {
            "id": user["id"],
            "full_name": user["full_name"],
            "email": user["email"]
        }

        return function(*args, **kwargs)

    return decorated


# =========================================================
# USER REGISTRATION
# =========================================================

@auth_bp.route("/auth/register", methods=["POST"])
def register():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    full_name = data.get("full_name")
    email = data.get("email")
    password = data.get("password")

    if not all(
        isinstance(value, str)
        for value in (full_name, email, password)
    ):
        return jsonify({
            "status": "error",
            "message": "Full name, email and password are required."
        }), 400

    full_name = full_name.strip()
    email = email.strip().lower()

    if not full_name or not email or not password:
        return jsonify({
            "status": "error",
            "message": "All fields must contain valid values."
        }), 400

    if len(password) < 8:
        return jsonify({
            "status": "error",
            "message": "Password must contain at least 8 characters."
        }), 400

    try:
        user = register_user(full_name, email, password)

        return jsonify({
            "status": "success",
            "message": "Account created successfully.",
            "user": user
        }), 201

    except Exception as error:

        if "UNIQUE constraint failed" in str(error):
            return jsonify({
                "status": "error",
                "message": "An account with this email already exists."
            }), 409

        raise


# =========================================================
# USER LOGIN
# =========================================================

@auth_bp.route("/auth/login", methods=["POST"])
def login():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    email = data.get("email")
    password = data.get("password")

    if not isinstance(email, str) or not isinstance(password, str):
        return jsonify({
            "status": "error",
            "message": "Email and password are required."
        }), 400

    email = email.strip().lower()

    if not email or not password:
        return jsonify({
            "status": "error",
            "message": "Email and password are required."
        }), 400

    user = authenticate_user(email, password)

    if user is None:
        return jsonify({
            "status": "error",
            "message": "Invalid email or password."
        }), 401

    token = create_access_token(user["id"])

    return jsonify({
        "status": "success",
        "message": "Login successful.",
        "token": token,
        "user": user,
        "expires_in": 86400
    }), 200


# =========================================================
# CURRENT USER
# =========================================================

@auth_bp.route("/auth/me", methods=["GET"])
@token_required
def get_current_user():

    return jsonify({
        "status": "success",
        "user": g.current_user
    }), 200
