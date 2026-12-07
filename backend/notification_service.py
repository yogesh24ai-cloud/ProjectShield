import json


def create_notification(
    connection,
    recipient_user_id,
    project_id,
    message,
    notification_type,
    title=None,
    payload=None,
    action_url=None,
    dedupe_key=None
):
    """Create an in-app notification."""

    statement = """
        INSERT INTO notifications (
            recipient_user_id,
            project_id,
            message,
            notification_type,
            title,
            payload_json,
            action_url,
            push_status,
            dedupe_key
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
    values = (
        recipient_user_id,
        project_id,
        message,
        notification_type,
        title or "ProjectShield notification",
        json.dumps(payload or {}, ensure_ascii=False),
        action_url,
        "pending",
        dedupe_key
    )

    if dedupe_key is not None:
        statement += " ON CONFLICT DO NOTHING"

    connection.execute(statement, values)


def notify_project_leader(
    connection,
    project_id,
    actor_user_id,
    message,
    notification_type,
    title,
    payload=None,
    action_url=None,
    dedupe_key=None
):
    """Notify the leader when another member changes project information."""

    leader = connection.execute(
        """
        SELECT user_id
        FROM project_members
        WHERE project_id = ?
          AND role = 'leader'
        LIMIT 1
        """,
        (project_id,)
    ).fetchone()

    if leader is None:
        return

    if leader["user_id"] == actor_user_id:
        return

    create_notification(
        connection=connection,
        recipient_user_id=leader["user_id"],
        project_id=project_id,
        message=message,
        notification_type=notification_type,
        title=title,
        payload=payload,
        action_url=action_url,
        dedupe_key=dedupe_key
    )


def notify_project_members(
    connection,
    project_id,
    excluded_user_id,
    message,
    notification_type,
    title,
    payload=None,
    action_url=None
):
    """Notify all project members except the specified user."""

    members = connection.execute(
        """
        SELECT user_id
        FROM project_members
        WHERE project_id = ?
          AND user_id != ?
        """,
        (project_id, excluded_user_id)
    ).fetchall()

    for member in members:
        create_notification(
            connection=connection,
            recipient_user_id=member["user_id"],
            project_id=project_id,
            message=message,
            notification_type=notification_type,
            title=title,
            payload=payload,
            action_url=action_url
        )
