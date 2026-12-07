from flask import Blueprint, jsonify, request, g

from backend.database import get_connection
from backend.auth_routes import token_required

notification_bp = Blueprint("notifications", __name__)


@notification_bp.route("/notifications", methods=["GET"])
@token_required
def get_notifications():
    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        rows = connection.execute(
            """
            SELECT
                n.id,
                n.project_id,
                n.message,
                n.notification_type,
                n.title,
                n.payload_json,
                n.action_url,
                n.read_at,
                n.push_status,
                n.created_at,
                p.name AS project_name
            FROM notifications n
            LEFT JOIN projects p ON p.id = n.project_id
            WHERE n.recipient_user_id = ?
            ORDER BY n.created_at DESC, n.id DESC
            LIMIT 100
            """,
            (user_id,)
        ).fetchall()

        unread = connection.execute(
            """
            SELECT COUNT(*) AS total
            FROM notifications
            WHERE recipient_user_id = ?
              AND read_at IS NULL
            """,
            (user_id,)
        ).fetchone()

        notifications = []

        import json

        for row in rows:
            item = dict(row)

            try:
                item["payload"] = (
                    json.loads(item.pop("payload_json"))
                    if item.get("payload_json")
                    else {}
                )
            except (ValueError, TypeError):
                item["payload"] = {}

            item["is_read"] = item["read_at"] is not None
            notifications.append(item)

        return jsonify({
            "status": "success",
            "notifications": notifications,
            "unread_count": unread["total"]
        }), 200

    finally:
        connection.close()


@notification_bp.route(
    "/notifications/<int:notification_id>/read",
    methods=["POST"]
)
@token_required
def mark_notification_read(notification_id):
    connection = get_connection()

    try:
        cursor = connection.execute(
            """
            UPDATE notifications
            SET read_at = CURRENT_TIMESTAMP
            WHERE id = ?
              AND recipient_user_id = ?
              AND read_at IS NULL
            """,
            (notification_id, g.current_user["id"])
        )

        connection.commit()

        if cursor.rowcount == 0:
            exists = connection.execute(
                """
                SELECT id
                FROM notifications
                WHERE id = ?
                  AND recipient_user_id = ?
                """,
                (notification_id, g.current_user["id"])
            ).fetchone()

            if exists is None:
                return jsonify({
                    "status": "error",
                    "message": "Notification not found."
                }), 404

        return jsonify({
            "status": "success",
            "message": "Notification marked as read."
        }), 200

    finally:
        connection.close()


@notification_bp.route(
    "/notifications/read-all",
    methods=["POST"]
)
@token_required
def mark_all_notifications_read():
    connection = get_connection()

    try:
        connection.execute(
            """
            UPDATE notifications
            SET read_at = CURRENT_TIMESTAMP
            WHERE recipient_user_id = ?
              AND read_at IS NULL
            """,
            (g.current_user["id"],)
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "All notifications marked as read."
        }), 200

    finally:
        connection.close()


@notification_bp.route(
    "/notifications/devices",
    methods=["POST"]
)
@token_required
def register_device():
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON."
        }), 400

    device_token = data.get("device_token")
    platform = data.get("platform")
    device_name = data.get("device_name")

    if not isinstance(device_token, str) or not device_token.strip():
        return jsonify({
            "status": "error",
            "message": "A valid device token is required."
        }), 400

    if len(device_token) > 4096:
        return jsonify({
            "status": "error",
            "message": "Device token is too long."
        }), 400

    if platform not in ("android", "ios", "web"):
        return jsonify({
            "status": "error",
            "message": "Platform must be android, ios, or web."
        }), 400

    if device_name is not None:
        if not isinstance(device_name, str) or len(device_name) > 200:
            return jsonify({
                "status": "error",
                "message": "Invalid device name."
            }), 400

    connection = get_connection()

    try:
        connection.execute(
            """
            INSERT INTO push_tokens (
                user_id,
                device_token,
                platform,
                device_name,
                is_active
            )
            VALUES (?, ?, ?, ?, 1)
            ON CONFLICT(device_token)
            DO UPDATE SET
                user_id = excluded.user_id,
                platform = excluded.platform,
                device_name = excluded.device_name,
                is_active = 1,
                updated_at = CURRENT_TIMESTAMP
            """,
            (
                g.current_user["id"],
                device_token.strip(),
                platform,
                device_name
            )
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Device registered successfully."
        }), 201

    finally:
        connection.close()


@notification_bp.route(
    "/notifications/devices",
    methods=["DELETE"]
)
@token_required
def deactivate_device():
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON."
        }), 400

    device_token = data.get("device_token")

    if not isinstance(device_token, str) or not device_token.strip():
        return jsonify({
            "status": "error",
            "message": "A valid device token is required."
        }), 400

    connection = get_connection()

    try:
        connection.execute(
            """
            UPDATE push_tokens
            SET is_active = 0,
                updated_at = CURRENT_TIMESTAMP
            WHERE user_id = ?
              AND device_token = ?
            """,
            (g.current_user["id"], device_token.strip())
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Device registration deactivated."
        }), 200

    finally:
        connection.close()
