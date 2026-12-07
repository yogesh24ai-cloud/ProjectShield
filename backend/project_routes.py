
import math
from datetime import date

from flask import Blueprint, request, jsonify, g

from backend.database import get_connection
from backend.auth_routes import token_required
from backend.notification_service import (
    create_notification,
    notify_project_leader
)


project_bp = Blueprint("projects", __name__)


# --------------------------------------------------
# COMMON PROJECT HELPERS
# --------------------------------------------------

def is_project_member(connection, project_id, user_id):
    return connection.execute(
        """
        SELECT role
        FROM project_members
        WHERE project_id = ? AND user_id = ?
        """,
        (project_id, user_id)
    ).fetchone()


def is_project_leader(connection, project_id, user_id):
    membership = is_project_member(
        connection, project_id, user_id
    )

    return membership is not None and membership["role"] == "leader"


# --------------------------------------------------
# 1. CREATE A PROJECT
# --------------------------------------------------

@project_bp.route("/projects", methods=["POST"])
@token_required
def create_project():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    name = data.get("name")
    description = data.get("description", "")

    if not isinstance(name, str) or not name.strip():
        return jsonify({
            "status": "error",
            "message": "Project name is required."
        }), 400

    if not isinstance(description, str):
        return jsonify({
            "status": "error",
            "message": "Description must be text."
        }), 400

    name = name.strip()
    description = description.strip()

    if len(name) > 150 or len(description) > 2000:
        return jsonify({
            "status": "error",
            "message": "Project name or description is too long."
        }), 400

    connection = get_connection()

    try:
        cursor = connection.execute(
            """
            INSERT INTO projects (name, description, created_by)
            VALUES (?, ?, ?)
            """,
            (name, description, g.current_user["id"])
        )

        project_id = cursor.lastrowid

        connection.execute(
            """
            INSERT INTO project_members
            (project_id, user_id, role)
            VALUES (?, ?, 'leader')
            """,
            (project_id, g.current_user["id"])
        )

        connection.execute(
            """
            INSERT INTO activity_logs
            (project_id, actor_user_id, action, entity_type,
             entity_id, details)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                g.current_user["id"],
                "created",
                "project",
                project_id,
                "Project created"
            )
        )

        project = connection.execute(
            """
            SELECT id, name, description, created_by,
                   status, created_at
            FROM projects
            WHERE id = ?
            """,
            (project_id,)
        ).fetchone()

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project created successfully.",
            "project": dict(project),
            "role": "leader"
        }), 201

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# --------------------------------------------------
# 2. GET ALL PROJECTS OF THE LOGGED-IN USER
# --------------------------------------------------

@project_bp.route("/projects", methods=["GET"])
@token_required
def get_projects():

    connection = get_connection()

    try:
        projects = connection.execute(
            """
            SELECT
                p.id,
                p.name,
                p.description,
                p.status,
                p.created_at,
                pm.role,
                COUNT(DISTINCT all_members.user_id) AS member_count
            FROM projects p
            JOIN project_members pm
                ON p.id = pm.project_id
            LEFT JOIN project_members all_members
                ON p.id = all_members.project_id
            WHERE pm.user_id = ?
            GROUP BY p.id
            ORDER BY p.created_at DESC
            """,
            (g.current_user["id"],)
        ).fetchall()

        return jsonify({
            "status": "success",
            "count": len(projects),
            "projects": [dict(project) for project in projects]
        }), 200

    finally:
        connection.close()


# --------------------------------------------------
# 3. GET PROJECT DETAILS AND TEAM MEMBERS
# --------------------------------------------------

@project_bp.route("/projects/<int:project_id>", methods=["GET"])
@token_required
def get_project(project_id):

    connection = get_connection()

    try:
        membership = is_project_member(
            connection, project_id, g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        project = connection.execute(
            """
            SELECT id, name, description, created_by,
                   status, created_at, updated_at,
                   objectives, scope, planned_budget,
                   planned_duration_months,
                   planned_start_date, planned_end_date
            FROM projects
            WHERE id = ?
            """,
            (project_id,)
        ).fetchone()

        members = connection.execute(
            """
            SELECT
                u.id,
                u.full_name,
                u.email,
                pm.role,
                pm.joined_at
            FROM project_members pm
            JOIN users u ON u.id = pm.user_id
            WHERE pm.project_id = ?
            ORDER BY
                CASE WHEN pm.role = 'leader' THEN 0 ELSE 1 END,
                u.full_name
            """,
            (project_id,)
        ).fetchall()

        return jsonify({
            "status": "success",
            "project": dict(project),
            "my_role": membership["role"],
            "members": [dict(member) for member in members]
        }), 200

    finally:
        connection.close()


# --------------------------------------------------
# 4. ADD A TEAM MEMBER
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/members",
    methods=["POST"]
)
@token_required
def add_project_member(project_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    email = data.get("email")

    if not isinstance(email, str) or not email.strip():
        return jsonify({
            "status": "error",
            "message": "Member email is required."
        }), 400

    email = email.strip().lower()

    connection = get_connection()

    try:
        if not is_project_leader(
            connection, project_id, g.current_user["id"]
        ):
            return jsonify({
                "status": "error",
                "message": "Only the project leader can add members."
            }), 403

        member = connection.execute(
            """
            SELECT id, full_name, email
            FROM users
            WHERE email = ?
            """,
            (email,)
        ).fetchone()

        if member is None:
            return jsonify({
                "status": "error",
                "message": "No registered user found with this email."
            }), 404

        if member["id"] == g.current_user["id"]:
            return jsonify({
                "status": "error",
                "message": "You are already the project leader."
            }), 409

        existing = is_project_member(
            connection, project_id, member["id"]
        )

        if existing is not None:
            return jsonify({
                "status": "error",
                "message": "This user is already a project member."
            }), 409

        connection.execute(
            """
            INSERT INTO project_members
            (project_id, user_id, role)
            VALUES (?, ?, 'member')
            """,
            (project_id, member["id"])
        )

        connection.execute(
            """
            INSERT INTO notifications
            (recipient_user_id, project_id, message,
             notification_type)
            VALUES (?, ?, ?, ?)
            """,
            (
                member["id"],
                project_id,
                "You have been added to a ProjectShield project.",
                "project_invitation"
            )
        )

        connection.execute(
            """
            INSERT INTO activity_logs
            (project_id, actor_user_id, action, entity_type,
             entity_id, details)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                g.current_user["id"],
                "added",
                "member",
                member["id"],
                f"Added {member['email']} to the project"
            )
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Team member added successfully.",
            "member": {
                "id": member["id"],
                "full_name": member["full_name"],
                "email": member["email"],
                "role": "member"
            }
        }), 201

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# --------------------------------------------------
# 5. GET PROJECT TEAM MEMBERS
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/members",
    methods=["GET"]
)
@token_required
def get_project_members(project_id):

    connection = get_connection()

    try:
        membership = is_project_member(
            connection, project_id, g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        members = connection.execute(
            """
            SELECT
                u.id,
                u.full_name,
                u.email,
                pm.role,
                pm.joined_at
            FROM project_members pm
            JOIN users u ON u.id = pm.user_id
            WHERE pm.project_id = ?
            ORDER BY pm.joined_at
            """,
            (project_id,)
        ).fetchall()

        return jsonify({
            "status": "success",
            "members": [dict(member) for member in members]
        }), 200

    finally:
        connection.close()


# --------------------------------------------------
# 6. CREATE A TASK
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/tasks",
    methods=["POST"]
)
@token_required
def create_task(project_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    title = data.get("title")
    description = data.get("description", "")
    assigned_to = data.get("assigned_to", g.current_user["id"])
    priority = data.get("priority", "medium")
    start_date = data.get("start_date")
    due_date = data.get("due_date")
    complexity = data.get("complexity", 3)

    if not isinstance(title, str) or not title.strip():
        return jsonify({
            "status": "error",
            "message": "Task title is required."
        }), 400

    if not isinstance(description, str):
        return jsonify({
            "status": "error",
            "message": "Description must be text."
        }), 400

    if len(title.strip()) > 200 or len(description) > 2000:
        return jsonify({
            "status": "error",
            "message": "Task title or description is too long."
        }), 400

    if type(assigned_to) is not int or assigned_to <= 0:
        return jsonify({
            "status": "error",
            "message": "Invalid assigned user ID."
        }), 400

    if priority not in ["low", "medium", "high", "critical"]:
        return jsonify({
            "status": "error",
            "message": "Invalid task priority."
        }), 400

    if type(complexity) is not int or not 1 <= complexity <= 5:
        return jsonify({
            "status": "error",
            "message": "Task complexity must be an integer between 1 and 5."
        }), 400

    for field_name, task_date in (
        ("start date", start_date),
        ("due date", due_date)
    ):
        if task_date is not None:
            if not isinstance(task_date, str):
                return jsonify({
                    "status": "error",
                    "message": f"{field_name.capitalize()} must be YYYY-MM-DD or null."
                }), 400

            try:
                if date.fromisoformat(task_date).isoformat() != task_date:
                    raise ValueError
            except ValueError:
                return jsonify({
                    "status": "error",
                    "message": f"Invalid {field_name}. Use YYYY-MM-DD."
                }), 400

    if start_date and due_date and start_date > due_date:
        return jsonify({
            "status": "error",
            "message": "Task start date must not be after its due date."
        }), 400

    connection = get_connection()

    try:
        creator_id = g.current_user["id"]

        membership = is_project_member(
            connection, project_id, creator_id
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        assigned_member = is_project_member(
            connection, project_id, assigned_to
        )

        if assigned_member is None:
            return jsonify({
                "status": "error",
                "message": "The assigned user is not a project member."
            }), 400

        if assigned_to != creator_id and membership["role"] != "leader":
            return jsonify({
                "status": "error",
                "message": "Only the project leader can assign tasks to other members."
            }), 403

        cursor = connection.execute(
            """
            INSERT INTO tasks (
                project_id, title, description,
                assigned_to, created_by, priority,
                start_date, due_date, complexity
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                title.strip(),
                description.strip(),
                assigned_to,
                creator_id,
                priority,
                start_date,
                due_date,
                complexity
            )
        )

        task_id = cursor.lastrowid

        connection.execute(
            """
            INSERT INTO activity_logs (
                project_id, actor_user_id, action,
                entity_type, entity_id, details
            )
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                creator_id,
                "created",
                "task",
                task_id,
                f"Created task: {title.strip()}"
            )
        )

        if assigned_to != creator_id:
            create_notification(
                connection=connection,
                recipient_user_id=assigned_to,
                project_id=project_id,
                message=f"You have been assigned a task: {title.strip()}",
                notification_type="task_assigned",
                title="New task assigned",
                payload={"task_id": task_id},
                action_url=f"/projects/{project_id}",
                dedupe_key=f"task_assigned:{task_id}:{assigned_to}"
            )

        task = connection.execute(
            "SELECT * FROM tasks WHERE id = ?",
            (task_id,)
        ).fetchone()

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Task created successfully.",
            "task": dict(task)
        }), 201

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# --------------------------------------------------
# 7. GET ALL TASKS IN A PROJECT
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/tasks",
    methods=["GET"]
)
@token_required
def get_project_tasks(project_id):

    connection = get_connection()

    try:
        membership = is_project_member(
            connection, project_id, g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        tasks = connection.execute(
            """
            SELECT
                t.*,
                assignee.full_name AS assigned_member_name,
                creator.full_name AS created_by_name
            FROM tasks t
            JOIN users assignee ON assignee.id = t.assigned_to
            JOIN users creator ON creator.id = t.created_by
            WHERE t.project_id = ?
            ORDER BY
                CASE t.priority
                    WHEN 'critical' THEN 1
                    WHEN 'high' THEN 2
                    WHEN 'medium' THEN 3
                    WHEN 'low' THEN 4
                END,
                t.due_date ASC
            """,
            (project_id,)
        ).fetchall()

        return jsonify({
            "status": "success",
            "count": len(tasks),
            "tasks": [dict(task) for task in tasks]
        }), 200

    finally:
        connection.close()


# --------------------------------------------------
# 8. GET A SINGLE TASK
# --------------------------------------------------

@project_bp.route(
    "/tasks/<int:task_id>",
    methods=["GET"]
)
@token_required
def get_task(task_id):

    connection = get_connection()

    try:
        task = connection.execute(
            """
            SELECT *
            FROM tasks
            WHERE id = ?
            """,
            (task_id,)
        ).fetchone()

        if task is None:
            return jsonify({
                "status": "error",
                "message": "Task not found."
            }), 404

        membership = is_project_member(
            connection, task["project_id"], g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this task."
            }), 403

        return jsonify({
            "status": "success",
            "task": dict(task)
        }), 200

    finally:
        connection.close()


# --------------------------------------------------
# 9. UPDATE TASK DETAILS, PROGRESS AND EVALUATION
# --------------------------------------------------

@project_bp.route(
    "/tasks/<int:task_id>",
    methods=["PUT"]
)
@token_required
def update_task(task_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict) or not data:
        return jsonify({
            "status": "error",
            "message": "Please provide valid task update data."
        }), 400

    allowed_fields = {
        "title", "description", "status",
        "priority", "progress", "start_date", "due_date",
        "assigned_to", "complexity", "quality_score"
    }

    if not set(data.keys()).issubset(allowed_fields):
        return jsonify({
            "status": "error",
            "message": "One or more update fields are not allowed."
        }), 400

    connection = get_connection()

    try:
        task = connection.execute(
            "SELECT * FROM tasks WHERE id = ?",
            (task_id,)
        ).fetchone()

        if task is None:
            return jsonify({
                "status": "error",
                "message": "Task not found."
            }), 404

        membership = is_project_member(
            connection, task["project_id"], g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this task."
            }), 403

        user_id = g.current_user["id"]
        is_leader = membership["role"] == "leader"
        is_assignee = task["assigned_to"] == user_id

        if not (is_leader or is_assignee):
            return jsonify({
                "status": "error",
                "message": "Only the project leader or assigned member can update this task."
            }), 403

        if not is_leader and not set(data).issubset({"status", "progress"}):
            return jsonify({
                "status": "error",
                "message": "Members may update only their assigned task status and progress."
            }), 403

        if "title" in data:
            if not isinstance(data["title"], str) or not data["title"].strip():
                return jsonify({
                    "status": "error",
                    "message": "Task title cannot be empty."
                }), 400

            if len(data["title"].strip()) > 200:
                return jsonify({
                    "status": "error",
                    "message": "Task title is too long."
                }), 400

        if "description" in data:
            if not isinstance(data["description"], str) or len(data["description"]) > 2000:
                return jsonify({
                    "status": "error",
                    "message": "Invalid task description."
                }), 400

        if "status" in data:
            if data["status"] not in [
                "todo", "in_progress", "blocked", "completed"
            ]:
                return jsonify({
                    "status": "error",
                    "message": "Invalid task status."
                }), 400

        if "priority" in data:
            if data["priority"] not in [
                "low", "medium", "high", "critical"
            ]:
                return jsonify({
                    "status": "error",
                    "message": "Invalid task priority."
                }), 400

        if "progress" in data:
            progress = data["progress"]

            if type(progress) is not int or not 0 <= progress <= 100:
                return jsonify({
                    "status": "error",
                    "message": "Progress must be an integer between 0 and 100."
                }), 400

        for field_name in ("start_date", "due_date"):
            if field_name in data:
                task_date = data[field_name]

                if task_date is not None:
                    if not isinstance(task_date, str):
                        return jsonify({
                            "status": "error",
                            "message": f"{field_name.capitalize()} must be YYYY-MM-DD or null."
                        }), 400

                    try:
                        if date.fromisoformat(task_date).isoformat() != task_date:
                            raise ValueError
                    except ValueError:
                        return jsonify({
                            "status": "error",
                            "message": f"Invalid {field_name}. Use YYYY-MM-DD."
                        }), 400

        final_start_date = data.get("start_date", task["start_date"])
        final_due_date = data.get("due_date", task["due_date"])

        if (
            final_start_date
            and final_due_date
            and final_start_date > final_due_date
        ):
            return jsonify({
                "status": "error",
                "message": "Task start date must not be after its due date."
            }), 400

        # Only the leader can reassign tasks.
        if "assigned_to" in data:
            if not is_leader:
                return jsonify({
                    "status": "error",
                    "message": "Only the project leader can reassign tasks."
                }), 403

            new_assignee = data["assigned_to"]

            if type(new_assignee) is not int or new_assignee <= 0:
                return jsonify({
                    "status": "error",
                    "message": "Invalid assigned user ID."
                }), 400

            if is_project_member(
                connection, task["project_id"], new_assignee
            ) is None:
                return jsonify({
                    "status": "error",
                    "message": "The assigned user is not a project member."
                }), 400

        # Only the leader can set task complexity.
        if "complexity" in data:
            if not is_leader:
                return jsonify({
                    "status": "error",
                    "message": "Only the project leader can change task complexity."
                }), 403

            complexity = data["complexity"]

            if type(complexity) is not int or not 1 <= complexity <= 5:
                return jsonify({
                    "status": "error",
                    "message": "Task complexity must be an integer between 1 and 5."
                }), 400

        # Only the leader can verify task quality.
        if "quality_score" in data:
            if not is_leader:
                return jsonify({
                    "status": "error",
                    "message": "Only the project leader can review task quality."
                }), 403

            quality_score = data["quality_score"]

            if (
                isinstance(quality_score, bool)
                or not isinstance(quality_score, (int, float))
                or not math.isfinite(quality_score)
                or not 1 <= quality_score <= 5
            ):
                return jsonify({
                    "status": "error",
                    "message": "Quality score must be a number between 1 and 5."
                }), 400

        updates = dict(data)

        if "title" in updates:
            updates["title"] = updates["title"].strip()

        if "description" in updates:
            updates["description"] = updates["description"].strip()

        if "quality_score" in updates:
            updates["quality_reviewed_by"] = user_id

        # Keep task status and progress synchronized.
        if updates.get("status") == "completed":
            updates["progress"] = 100

        elif updates.get("status") == "todo":
            updates["progress"] = 0

        elif updates.get("status") == "blocked":
            updates.setdefault("progress", task["progress"])

        elif updates.get("status") == "in_progress":
            if updates.get("progress", task["progress"]) in [0, 100]:
                updates["progress"] = 50

        elif "progress" in updates:
            if updates["progress"] == 100:
                updates["status"] = "completed"

            elif updates["progress"] == 0:
                updates["status"] = "todo"

            elif "status" not in updates:
                updates["status"] = "in_progress"

        # Automatically record the first completion date.
        final_status = updates.get("status", task["status"])

        completion_sql = ""

        if final_status == "completed" and task["status"] != "completed":
            completion_sql = ", completed_at = CURRENT_TIMESTAMP"

        elif final_status != "completed" and task["status"] == "completed":
            updates["completed_at"] = None

        changed_fields = [
            field
            for field, value in updates.items()
            if field != "quality_reviewed_by" and value != task[field]
        ]

        if not changed_fields:
            return jsonify({
                "status": "success",
                "message": "Task is already up to date.",
                "task": dict(task)
            }), 200

        fields = list(updates.keys())

        assignments = ", ".join(
            f"{field} = ?" for field in fields
        )

        values = [updates[field] for field in fields]
        values.append(task_id)

        connection.execute(
            f"""
            UPDATE tasks
            SET {assignments}{completion_sql},
                updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            values
        )

        connection.execute(
            """
            INSERT INTO activity_logs (
                project_id, actor_user_id, action,
                entity_type, entity_id, details
            )
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                task["project_id"],
                user_id,
                "updated",
                "task",
                task_id,
                "Updated task details, evaluation or progress"
            )
        )

        task_title = updates.get("title", task["title"])
        task_url = f"/projects/{task['project_id']}"

        if not is_leader and {"status", "progress"}.intersection(changed_fields):
            event_type = (
                "task_completed"
                if final_status == "completed"
                else "task_progress"
            )
            event_title = (
                "Task completed"
                if final_status == "completed"
                else "Task progress updated"
            )
            notify_project_leader(
                connection=connection,
                project_id=task["project_id"],
                actor_user_id=user_id,
                message=(
                    f"{g.current_user['full_name']} "
                    f"{'completed' if final_status == 'completed' else 'updated'} "
                    f"task: {task_title}"
                ),
                notification_type=event_type,
                title=event_title,
                payload={"task_id": task_id, "progress": updates.get(
                    "progress", task["progress"]
                )},
                action_url=task_url
            )
        elif (
            is_leader
            and final_status == "completed"
            and task["status"] != "completed"
            and task["assigned_to"] != user_id
        ):
            create_notification(
                connection=connection,
                recipient_user_id=task["assigned_to"],
                project_id=task["project_id"],
                message=f"The task has been marked complete: {task_title}",
                notification_type="task_completed",
                title="Task completed",
                payload={"task_id": task_id},
                action_url=task_url
            )

        if (
            is_leader
            and "assigned_to" in changed_fields
            and updates["assigned_to"] != user_id
        ):
            create_notification(
                connection=connection,
                recipient_user_id=updates["assigned_to"],
                project_id=task["project_id"],
                message=f"You have been assigned a task: {task_title}",
                notification_type="task_assigned",
                title="New task assigned",
                payload={"task_id": task_id},
                action_url=task_url
            )

        updated_task = connection.execute(
            "SELECT * FROM tasks WHERE id = ?",
            (task_id,)
        ).fetchone()

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Task updated successfully.",
            "task": dict(updated_task)
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# --------------------------------------------------
# 10. RECORD A PROJECT MONITORING UPDATE
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/monitoring",
    methods=["POST"]
)
@token_required
def create_monitoring_update(project_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    allowed_fields = {
        "actual_budget",
        "completion_percentage",
        "quality_score",
        "schedule_delay_days",
        "notes",
        "work_completed",
        "work_in_progress",
        "blockers",
        "resource_issues",
        "delay_information",
        "remarks"
    }

    if not set(data.keys()).issubset(allowed_fields):
        return jsonify({
            "status": "error",
            "message": "Invalid monitoring field provided."
        }), 400

    if not data:
        return jsonify({
            "status": "error",
            "message": "Please provide at least one monitoring value."
        }), 400

    actual_budget = data.get("actual_budget")
    completion = data.get("completion_percentage")
    quality = data.get("quality_score")
    delay = data.get("schedule_delay_days")
    notes = data.get("notes", data.get("remarks"))
    remarks = data.get("remarks", notes)
    text_fields = {
        "work_completed": data.get("work_completed"),
        "work_in_progress": data.get("work_in_progress"),
        "blockers": data.get("blockers"),
        "resource_issues": data.get("resource_issues"),
        "delay_information": data.get("delay_information"),
        "remarks": remarks
    }

    if actual_budget is not None:
        if (
            isinstance(actual_budget, bool)
            or not isinstance(actual_budget, (int, float))
            or not math.isfinite(actual_budget)
            or actual_budget < 0
        ):
            return jsonify({
                "status": "error",
                "message": "Actual budget must be a valid non-negative number."
            }), 400

    if completion is not None:
        if (
            isinstance(completion, bool)
            or not isinstance(completion, (int, float))
            or not math.isfinite(completion)
            or not 0 <= completion <= 100
        ):
            return jsonify({
                "status": "error",
                "message": "Completion must be between 0 and 100."
            }), 400

    if quality is not None:
        if (
            isinstance(quality, bool)
            or not isinstance(quality, (int, float))
            or not math.isfinite(quality)
            or not 1 <= quality <= 5
        ):
            return jsonify({
                "status": "error",
                "message": "Quality score must be between 1 and 5."
            }), 400

    if delay is not None:
        if type(delay) is not int or delay < 0:
            return jsonify({
                "status": "error",
                "message": "Schedule delay must be a non-negative integer."
            }), 400

    for field_name, value in text_fields.items():
        if value is not None and (
            not isinstance(value, str) or len(value) > 2000
        ):
            return jsonify({
                "status": "error",
                "message": (
                    f"{field_name.replace('_', ' ').capitalize()} must be "
                    "text with at most 2000 characters."
                )
            }), 400

    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        membership = is_project_member(
            connection, project_id, user_id
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        cursor = connection.execute(
            """
            INSERT INTO project_updates (
                project_id,
                created_by,
                actual_budget,
                completion_percentage,
                quality_score,
                schedule_delay_days,
                notes,
                work_completed,
                work_in_progress,
                blockers,
                resource_issues,
                delay_information,
                remarks
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                user_id,
                actual_budget,
                completion,
                quality,
                delay,
                notes.strip() if isinstance(notes, str) else None,
                text_fields["work_completed"].strip()
                if isinstance(text_fields["work_completed"], str) else None,
                text_fields["work_in_progress"].strip()
                if isinstance(text_fields["work_in_progress"], str) else None,
                text_fields["blockers"].strip()
                if isinstance(text_fields["blockers"], str) else None,
                text_fields["resource_issues"].strip()
                if isinstance(text_fields["resource_issues"], str) else None,
                text_fields["delay_information"].strip()
                if isinstance(text_fields["delay_information"], str) else None,
                text_fields["remarks"].strip()
                if isinstance(text_fields["remarks"], str) else None
            )
        )

        update_id = cursor.lastrowid

        connection.execute(
            """
            INSERT INTO activity_logs (
                project_id, actor_user_id, action,
                entity_type, entity_id, details
            )
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                user_id,
                "created",
                "monitoring_update",
                update_id,
                "Project monitoring information recorded"
            )
        )

        notify_project_leader(
            connection=connection,
            project_id=project_id,
            actor_user_id=user_id,
            message=(
                f"{g.current_user['full_name']} submitted a project "
                "monitoring update."
            ),
            notification_type="monitoring_updated",
            title="New project update",
            payload={"update_id": update_id},
            action_url=f"/projects/{project_id}",
            dedupe_key=f"monitoring_update:{update_id}"
        )

        update = connection.execute(
            """
            SELECT
                pu.*,
                u.full_name AS created_by_name
            FROM project_updates pu
            JOIN users u ON u.id = pu.created_by
            WHERE pu.id = ?
            """,
            (update_id,)
        ).fetchone()

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project monitoring update recorded successfully.",
            "monitoring": dict(update)
        }), 201

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# --------------------------------------------------
# 11. GET PROJECT MONITORING HISTORY
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/monitoring",
    methods=["GET"]
)
@token_required
def get_monitoring_history(project_id):

    connection = get_connection()

    try:
        membership = is_project_member(
            connection, project_id, g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        updates = connection.execute(
            """
            SELECT
                pu.*,
                u.full_name AS created_by_name
            FROM project_updates pu
            JOIN users u ON u.id = pu.created_by
            WHERE pu.project_id = ?
            ORDER BY pu.created_at ASC, pu.id ASC
            """,
            (project_id,)
        ).fetchall()

        return jsonify({
            "status": "success",
            "count": len(updates),
            "monitoring_history": [
                dict(update) for update in updates
            ]
        }), 200

    finally:
        connection.close()


# --------------------------------------------------
# 12. GET LATEST PROJECT MONITORING UPDATE
# --------------------------------------------------

@project_bp.route(
    "/projects/<int:project_id>/monitoring/latest",
    methods=["GET"]
)
@token_required
def get_latest_monitoring_update(project_id):

    connection = get_connection()

    try:
        membership = is_project_member(
            connection, project_id, g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        update = connection.execute(
            """
            SELECT
                pu.*,
                u.full_name AS created_by_name
            FROM project_updates pu
            JOIN users u ON u.id = pu.created_by
            WHERE pu.project_id = ?
            ORDER BY pu.created_at DESC, pu.id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        if update is None:
            return jsonify({
                "status": "success",
                "message": "No monitoring updates found for this project.",
                "monitoring": None
            }), 200

        return jsonify({
            "status": "success",
            "monitoring": dict(update)
        }), 200

    finally:
        connection.close()


@project_bp.route(
    "/projects/<int:project_id>/monitoring/dashboard",
    methods=["GET"]
)
@token_required
def get_monitoring_dashboard(project_id):
    connection = get_connection()

    try:
        membership = is_project_member(
            connection, project_id, g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        project = connection.execute(
            """
            SELECT id, status, planned_start_date, planned_end_date
            FROM projects
            WHERE id = ?
            """,
            (project_id,)
        ).fetchone()

        tasks = connection.execute(
            """
            SELECT
                t.id,
                t.title,
                t.assigned_to,
                t.status,
                t.progress,
                t.due_date,
                assignee.full_name AS assigned_member_name
            FROM tasks t
            LEFT JOIN users assignee ON assignee.id = t.assigned_to
            WHERE t.project_id = ?
            ORDER BY t.id
            """,
            (project_id,)
        ).fetchall()
        task_items = [dict(task) for task in tasks]

        total_tasks = len(task_items)
        completed_count = sum(
            task["status"] == "completed" for task in task_items
        )
        pending_count = sum(
            task["status"] == "todo" for task in task_items
        )
        in_progress_count = sum(
            task["status"] == "in_progress" for task in task_items
        )
        blocked_count = sum(
            task["status"] == "blocked" for task in task_items
        )
        today = date.today()
        overdue_tasks = [
            task for task in task_items
            if (
                task["status"] != "completed"
                and task["due_date"] is not None
                and task["due_date"] < today.isoformat()
            )
        ]
        progress = (
            round(
                sum(task["progress"] for task in task_items) / total_tasks,
                1
            )
            if total_tasks
            else 0.0
        )

        leaders = connection.execute(
            """
            SELECT user_id
            FROM project_members
            WHERE project_id = ? AND role = 'leader'
            """,
            (project_id,)
        ).fetchall()
        leader_ids = {row["user_id"] for row in leaders}

        for task in overdue_tasks:
            recipient_ids = set(leader_ids)
            if task["assigned_to"] is not None:
                recipient_ids.add(task["assigned_to"])

            for recipient_id in recipient_ids:
                create_notification(
                    connection=connection,
                    recipient_user_id=recipient_id,
                    project_id=project_id,
                    message=(
                        f"Task '{task['title']}' is overdue "
                        f"(due {task['due_date']})."
                    ),
                    notification_type="task_overdue",
                    title="Task overdue",
                    payload={"task_id": task["id"]},
                    action_url=f"/projects/{project_id}",
                    dedupe_key=(
                        f"task_overdue:{task['id']}:{task['due_date']}:"
                        f"{recipient_id}"
                    )
                )

        members = connection.execute(
            """
            SELECT u.id, u.full_name, u.email, pm.role
            FROM project_members pm
            JOIN users u ON u.id = pm.user_id
            WHERE pm.project_id = ?
            ORDER BY CASE WHEN pm.role = 'leader' THEN 0 ELSE 1 END,
                     u.full_name
            """,
            (project_id,)
        ).fetchall()
        member_summaries = []

        for member in members:
            assigned_tasks = [
                task for task in task_items
                if task["assigned_to"] == member["id"]
            ]
            member_task_count = len(assigned_tasks)
            member_summaries.append({
                **dict(member),
                "task_count": member_task_count,
                "progress_percentage": (
                    round(
                        sum(task["progress"] for task in assigned_tasks)
                        / member_task_count,
                        1
                    )
                    if member_task_count
                    else 0.0
                ),
                "pending_tasks": sum(
                    task["status"] == "todo" for task in assigned_tasks
                ),
                "overdue_tasks": sum(
                    task in overdue_tasks for task in assigned_tasks
                ),
                "tasks": assigned_tasks
            })

        latest_update = connection.execute(
            """
            SELECT id, created_at, created_by, blockers, remarks
            FROM project_updates
            WHERE project_id = ?
            ORDER BY created_at DESC, id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        insights = []
        start_value = project["planned_start_date"]
        end_value = project["planned_end_date"]

        if start_value and end_value and end_value > start_value:
            start_day = date.fromisoformat(start_value)
            end_day = date.fromisoformat(end_value)
            duration_days = (end_day - start_day).days
            elapsed_days = (today - start_day).days
            expected_progress = round(
                max(0.0, min(100.0, elapsed_days / duration_days * 100)),
                1
            )
            if progress + 10 < expected_progress:
                insights.append({
                    "type": "schedule",
                    "severity": "warning",
                    "message": (
                        f"Project progress is behind schedule: "
                        f"{progress:.1f}% actual task progress versus "
                        f"{expected_progress:.1f}% expected by date."
                    )
                })

        if pending_count:
            insights.append({
                "type": "pending_tasks",
                "severity": "info",
                "message": (
                    f"{pending_count} task"
                    f"{'s are' if pending_count != 1 else ' is'} "
                    "not started."
                )
            })

        if overdue_tasks:
            delayed_members = sorted({
                task["assigned_member_name"]
                for task in overdue_tasks
                if task["assigned_member_name"]
            })
            detail = (
                f" Assigned members: {', '.join(delayed_members)}."
                if delayed_members
                else ""
            )
            insights.append({
                "type": "overdue_tasks",
                "severity": "danger",
                "message": (
                    f"{len(overdue_tasks)} task"
                    f"{'s are' if len(overdue_tasks) != 1 else ' is'} "
                    f"overdue.{detail}"
                )
            })

        if blocked_count:
            insights.append({
                "type": "blockers",
                "severity": "danger",
                "message": (
                    f"{blocked_count} blocked task"
                    f"{'s need' if blocked_count != 1 else ' needs'} "
                    "attention."
                )
            })

        if latest_update is None:
            insights.append({
                "type": "stale_updates",
                "severity": "warning",
                "message": "No project monitoring updates have been submitted."
            })
        elif (
            date.fromisoformat(latest_update["created_at"][:10])
            < today.fromordinal(today.toordinal() - 14)
        ):
            insights.append({
                "type": "stale_updates",
                "severity": "warning",
                "message": "No project monitoring update has been submitted in the last 14 days."
            })

        if latest_update and latest_update["blockers"]:
            insights.append({
                "type": "reported_blockers",
                "severity": "warning",
                "message": "The latest project update reports blockers that need attention."
            })

        connection.commit()

        return jsonify({
            "status": "success",
            "dashboard": {
                "current_user_id": g.current_user["id"],
                "project_status": project["status"],
                "planned_start_date": project["planned_start_date"],
                "planned_end_date": project["planned_end_date"],
                "progress_percentage": progress,
                "progress_rule": (
                    "Arithmetic mean of task progress percentages; "
                    "projects with no tasks are 0%."
                ),
                "task_counts": {
                    "total": total_tasks,
                    "completed": completed_count,
                    "pending": pending_count,
                    "in_progress": in_progress_count,
                    "blocked": blocked_count,
                    "overdue": len(overdue_tasks)
                },
                "overdue_task_ids": [task["id"] for task in overdue_tasks],
                "latest_update": (
                    dict(latest_update) if latest_update else None
                ),
                "members": member_summaries,
                "insights": insights
            }
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()

# =========================================================
# 13. REQUEST PROJECT COMPLETION
# =========================================================

@project_bp.route(
    "/projects/<int:project_id>/completion-request",
    methods=["POST"]
)
@token_required
def request_project_completion(project_id):

    data = request.get_json(silent=True) or {}
    note = data.get("request_note", "")

    if not isinstance(note, str) or len(note) > 2000:
        return jsonify({
            "status": "error",
            "message": "Completion note must be text with at most 2000 characters."
        }), 400

    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        membership = is_project_member(
            connection, project_id, user_id
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        if membership["role"] != "member":
            return jsonify({
                "status": "error",
                "message": "Only a team member can submit a completion request."
            }), 403

        project = connection.execute(
            "SELECT id, name, status FROM projects WHERE id = ?",
            (project_id,)
        ).fetchone()

        if project["status"] == "completed":
            return jsonify({
                "status": "error",
                "message": "This project is already completed."
            }), 409

        pending = connection.execute(
            """
            SELECT id
            FROM completion_requests
            WHERE project_id = ? AND status = 'pending'
            """,
            (project_id,)
        ).fetchone()

        if pending is not None:
            return jsonify({
                "status": "error",
                "message": "A completion request is already pending for this project."
            }), 409

        cursor = connection.execute(
            """
            INSERT INTO completion_requests (
                project_id,
                requested_by,
                request_note
            )
            VALUES (?, ?, ?)
            """,
            (project_id, user_id, note.strip())
        )

        request_id = cursor.lastrowid

        connection.execute(
            """
            UPDATE projects
            SET completion_requested_at = CURRENT_TIMESTAMP,
                updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            (project_id,)
        )

        leader = connection.execute(
            """
            SELECT user_id
            FROM project_members
            WHERE project_id = ? AND role = 'leader'
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        if leader is not None:
            connection.execute(
                """
                INSERT INTO notifications (
                    recipient_user_id,
                    project_id,
                    title,
                    message,
                    notification_type
                )
                VALUES (?, ?, ?, ?, ?)
                """,
                (
                    leader["user_id"],
                    project_id,
                    "Project completion requested",
                    f"{g.current_user['full_name']} requested completion of project '{project['name']}'.",
                    "completion_requested"
                )
            )

        connection.execute(
            """
            INSERT INTO activity_logs (
                project_id,
                actor_user_id,
                action,
                entity_type,
                entity_id,
                details
            )
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                user_id,
                "requested",
                "project_completion",
                request_id,
                "Team member requested project completion."
            )
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project completion request submitted successfully.",
            "request_id": request_id
        }), 201

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# =========================================================
# 15. LEADER APPROVES OR REJECTS COMPLETION REQUEST
# =========================================================

@project_bp.route(
    "/completion-requests/<int:request_id>/review",
    methods=["PUT"]
)
@token_required
def review_completion_request(request_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    decision = data.get("decision")
    review_note = data.get("review_note", "")

    if decision not in ["approved", "rejected"]:
        return jsonify({
            "status": "error",
            "message": "Decision must be approved or rejected."
        }), 400

    if not isinstance(review_note, str) or len(review_note) > 2000:
        return jsonify({
            "status": "error",
            "message": "Review note must be text with at most 2000 characters."
        }), 400

    if decision == "rejected" and not review_note.strip():
        return jsonify({
            "status": "error",
            "message": "Please include a reason for rejecting the request."
        }), 400

    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        completion_request = connection.execute(
            """
            SELECT *
            FROM completion_requests
            WHERE id = ?
            """,
            (request_id,)
        ).fetchone()

        if completion_request is None:
            return jsonify({
                "status": "error",
                "message": "Completion request not found."
            }), 404

        project_id = completion_request["project_id"]

        if not is_project_leader(
            connection, project_id, user_id
        ):
            return jsonify({
                "status": "error",
                "message": "Only the project leader can review completion requests."
            }), 403

        if completion_request["status"] != "pending":
            return jsonify({
                "status": "error",
                "message": "This completion request has already been reviewed."
            }), 409

        project = connection.execute(
            """
            SELECT name, status
            FROM projects
            WHERE id = ?
            """,
            (project_id,)
        ).fetchone()

        if project["status"] == "completed":
            return jsonify({
                "status": "error",
                "message": "This project is already completed."
            }), 409

        if decision == "approved":
            return jsonify({
                "status": "error",
                "message": (
                    "Completion approval must use the approval endpoint so "
                    "evaluation and the achievement report are saved together."
                )
            }), 409

        connection.execute(
            """
            UPDATE completion_requests
            SET status = ?,
                reviewed_by = ?,
                review_note = ?,
                reviewed_at = CURRENT_TIMESTAMP
            WHERE id = ? AND status = 'pending'
            """,
            (
                decision,
                user_id,
                review_note.strip(),
                request_id
            )
        )

        if decision == "approved":
            connection.execute(
                """
                UPDATE projects
                SET status = 'completed',
                    completed_at = CURRENT_TIMESTAMP,
                    completed_by = ?,
                    updated_at = CURRENT_TIMESTAMP
                WHERE id = ?
                """,
                (user_id, project_id)
            )

        connection.execute(
            """
            INSERT INTO notifications (
                recipient_user_id,
                project_id,
                title,
                message,
                notification_type
            )
            VALUES (?, ?, ?, ?, ?)
            """,
            (
                completion_request["requested_by"],
                project_id,
                "Completion request reviewed",
                (
                    f"Your completion request for '{project['name']}' "
                    f"has been {decision}."
                ),
                f"completion_{decision}"
            )
        )

        connection.execute(
            """
            INSERT INTO activity_logs (
                project_id,
                actor_user_id,
                action,
                entity_type,
                entity_id,
                details
            )
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (
                project_id,
                user_id,
                decision,
                "project_completion",
                request_id,
                f"Project completion request {decision}. "
                f"Review note: {review_note.strip()}"
            )
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": (
                "Project completion approved."
                if decision == "approved"
                else "Project completion request rejected."
            ),
            "decision": decision,
            "project_status": (
                "completed" if decision == "approved" else project["status"]
            )
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()
