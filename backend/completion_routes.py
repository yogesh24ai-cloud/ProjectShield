
import json
import sqlite3
from datetime import date

from flask import Blueprint, request, jsonify, g

from backend.database import get_connection
from backend.auth_routes import token_required
from backend.evaluation_routes import (
    is_project_member,
    get_project_or_error,
    perform_evaluation,
    generate_recommendations
)
from backend.notification_service import (
    create_notification,
    notify_project_members
)

completion_bp = Blueprint("completion", __name__)


# =========================================================
# VALIDATE COMPLETION APPROVAL DATA
# =========================================================

def valid_completion_data(data):
    allowed = {
        "objectives_score",
        "planning_score",
        "collaboration_score",
        "notes"
    }

    if not isinstance(data, dict):
        return False

    if not set(data.keys()).issubset(allowed):
        return False

    if "notes" in data:
        if not isinstance(data["notes"], str) or len(data["notes"]) > 2000:
            return False

    return True


# =========================================================
# 1. TEAM MEMBER REQUESTS PROJECT COMPLETION
# =========================================================

@completion_bp.route(
    "/projects/<int:project_id>/completion-requests",
    methods=["POST"]
)
@token_required
def request_project_completion(project_id):

    data = request.get_json(silent=True)

    if data is None:
        data = {}

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON."
        }), 400

    note = data.get("request_note", "")

    if not isinstance(note, str) or len(note) > 2000:
        return jsonify({
            "status": "error",
            "message": "Request note must be text with at most 2000 characters."
        }), 400

    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        membership = is_project_member(
            connection,
            project_id,
            user_id
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        if membership["role"] == "leader":
            return jsonify({
                "status": "error",
                "message": "The project leader cannot submit a member completion request."
            }), 403

        project = get_project_or_error(
            connection,
            project_id
        )

        if project is None:
            return jsonify({
                "status": "error",
                "message": "Project not found."
            }), 404

        if project["status"] == "completed":
            return jsonify({
                "status": "error",
                "message": "This project is already completed."
            }), 409

        pending = connection.execute(
            """
            SELECT id
            FROM completion_requests
            WHERE project_id = ?
              AND status = 'pending'
            """,
            (project_id,)
        ).fetchone()

        if pending:
            return jsonify({
                "status": "error",
                "message": "A completion request is already awaiting leader review.",
                "request_id": pending["id"]
            }), 409

        # Create completion request.
        cursor = connection.execute(
            """
            INSERT INTO completion_requests (
                project_id,
                requested_by,
                request_note,
                status
            )
            VALUES (?, ?, ?, 'pending')
            """,
            (
                project_id,
                user_id,
                note.strip()
            )
        )

        request_id = cursor.lastrowid

        # Record the completion request timestamp.
        connection.execute(
            """
            UPDATE projects
            SET completion_requested_at = CURRENT_TIMESTAMP,
                updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            (project_id,)
        )

        # Find project leader.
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

        # Notify project leader.
        if leader:
            create_notification(
                connection,
                leader["user_id"],
                project_id,
                f"{g.current_user['full_name']} requested project completion.",
                "completion_requested",
                "Project completion requested",
                {
                    "request_id": request_id,
                    "requested_by": user_id
                },
                f"/projects/{project_id}/completion-requests"
            )

        # Record activity.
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
                "completion_requested",
                "completion_request",
                request_id,
                "A team member requested project completion."
            )
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Completion request submitted for leader approval.",
            "request_id": request_id
        }), 201

    except sqlite3.IntegrityError as error:
        connection.rollback()
        if "completion_requests.project_id" not in str(error):
            raise
        return jsonify({
            "status": "error",
            "message": "A completion request is already awaiting leader review."
        }), 409

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# =========================================================
# 2. GET PROJECT COMPLETION REQUESTS
# =========================================================

@completion_bp.route(
    "/projects/<int:project_id>/completion-requests",
    methods=["GET"]
)
@token_required
def get_completion_requests(project_id):

    connection = get_connection()

    try:
        membership = is_project_member(
            connection,
            project_id,
            g.current_user["id"]
        )

        if membership is None:
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        rows = connection.execute(
            """
            SELECT
                cr.id,
                cr.project_id,
                cr.requested_by,
                cr.request_note,
                cr.status,
                cr.reviewed_by,
                cr.review_note,
                cr.requested_at,
                cr.reviewed_at,
                requester.full_name AS requester_name,
                reviewer.full_name AS reviewer_name

            FROM completion_requests cr

            JOIN users requester
                ON requester.id = cr.requested_by

            LEFT JOIN users reviewer
                ON reviewer.id = cr.reviewed_by

            WHERE cr.project_id = ?

            ORDER BY cr.requested_at DESC, cr.id DESC
            """,
            (project_id,)
        ).fetchall()

        return jsonify({
            "status": "success",
            "requests": [
                dict(row) for row in rows
            ]
        }), 200

    finally:
        connection.close()


# =========================================================
# 3. LEADER APPROVES PROJECT COMPLETION
# =========================================================

@completion_bp.route(
    "/projects/<int:project_id>/completion-requests/<int:request_id>/approve",
    methods=["POST"]
)
@token_required
def approve_completion_request(project_id, request_id):

    data = request.get_json(silent=True)

    if data is None:
        data = {}

    if not valid_completion_data(data):
        return jsonify({
            "status": "error",
            "message": "Invalid completion evaluation data."
        }), 400

    connection = get_connection()

    try:
        connection.execute("BEGIN IMMEDIATE")
        user_id = g.current_user["id"]

        # Verify project leader.
        membership = is_project_member(
            connection,
            project_id,
            user_id
        )

        if membership is None or membership["role"] != "leader":
            return jsonify({
                "status": "error",
                "message": "Only the project leader can approve completion."
            }), 403

        project = get_project_or_error(
            connection,
            project_id
        )

        if project is None:
            return jsonify({
                "status": "error",
                "message": "Project not found."
            }), 404

        if project["status"] == "completed":
            return jsonify({
                "status": "error",
                "message": "The project is already completed."
            }), 409

        # Find pending completion request.
        completion_request = connection.execute(
            """
            SELECT *
            FROM completion_requests
            WHERE id = ?
              AND project_id = ?
              AND status = 'pending'
            """,
            (request_id, project_id)
        ).fetchone()

        if completion_request is None:
            return jsonify({
                "status": "error",
                "message": "Pending completion request not found."
            }), 404

        if completion_request["requested_by"] == user_id:
            return jsonify({
                "status": "error",
                "message": "You cannot approve your own completion request."
            }), 403

        existing_report = connection.execute(
            """
            SELECT id
            FROM achievement_reports
            WHERE project_id = ?
            ORDER BY generated_at DESC, id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        if existing_report is not None:
            return jsonify({
                "status": "error",
                "message": "An achievement report already exists for this project."
            }), 409

        # Calculate project evaluation.
        evaluation = perform_evaluation(
            connection,
            project_id,
            user_id,
            data
        )

        # Get latest monitoring information.
        monitoring = connection.execute(
            """
            SELECT *
            FROM project_updates
            WHERE project_id = ?
            ORDER BY created_at DESC, id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        monitoring_data = (
            dict(monitoring) if monitoring else None
        )

        project_tasks = connection.execute(
            """
            SELECT
                t.id,
                t.title,
                t.status,
                t.progress,
                t.due_date,
                u.full_name AS assigned_member_name
            FROM tasks t
            LEFT JOIN users u ON u.id = t.assigned_to
            WHERE t.project_id = ?
            ORDER BY t.id
            """,
            (project_id,)
        ).fetchall()

        today = date.today().isoformat()
        task_summary = {
            "total": len(project_tasks),
            "completed": sum(
                task["status"] == "completed" or task["progress"] >= 100
                for task in project_tasks
            ),
            "in_progress": sum(
                task["status"] == "in_progress" for task in project_tasks
            ),
            "pending": sum(
                task["status"] == "todo" for task in project_tasks
            ),
            "blocked": sum(
                task["status"] == "blocked" for task in project_tasks
            ),
            "overdue": sum(
                task["status"] != "completed"
                and task["due_date"] is not None
                and task["due_date"] < today
                for task in project_tasks
            )
        }
        important_achievements = [
            {
                "task_id": task["id"],
                "title": task["title"],
                "completed_by": task["assigned_member_name"]
            }
            for task in project_tasks
            if task["status"] == "completed"
        ]

        monitoring_update_count = connection.execute(
            """
            SELECT COUNT(*) AS count
            FROM project_updates
            WHERE project_id = ?
            """,
            (project_id,)
        ).fetchone()["count"]

        # Collect individual member contributions.
        individual_contributions = []

        for individual in evaluation["individual_scores"]:

            member_tasks = connection.execute(
                """
                SELECT
                    id,
                    title,
                    status,
                    progress,
                    complexity,
                    quality_score,
                    due_date,
                    completed_at
                FROM tasks
                WHERE project_id = ?
                  AND assigned_to = ?
                ORDER BY id
                """,
                (
                    project_id,
                    individual["user_id"]
                )
            ).fetchall()

            individual_contributions.append({
                **individual,
                "tasks": [
                    dict(task) for task in member_tasks
                ]
            })

        # Assess project objectives.
        objectives_score = (
            evaluation["project_score"]["components"]["objectives_score"]
        )

        if objectives_score is None:
            objectives_status = "not_assessed"

        elif objectives_score >= 80:
            objectives_status = "achieved"

        elif objectives_score >= 50:
            objectives_status = "partially_achieved"

        else:
            objectives_status = "not_achieved"

        # Generate recommendations.
        recommendations = generate_recommendations(
            evaluation,
            monitoring_data
        )

        # Compare planned and actual budget.
        budget_comparison = None

        if (
            project["planned_budget"] is not None
            and monitoring_data is not None
            and monitoring_data["actual_budget"] is not None
        ):

            planned = float(project["planned_budget"])
            actual = float(monitoring_data["actual_budget"])

            budget_comparison = {
                "planned_budget": planned,
                "actual_budget": actual,
                "difference": round(actual - planned, 2),
                "within_budget": actual <= planned
            }

        # Build final achievement report.
        report = {
            "report_title": "ProjectShield Project Achievement Report",

            "project": {
                "id": project["id"],
                "name": project["name"],
                "description": project["description"],
                "objectives": project["objectives"],
                "scope": project["scope"],
                "planned_budget": project["planned_budget"],
                "planned_duration_months": project["planned_duration_months"],
                "planned_start_date": project["planned_start_date"],
                "planned_end_date": project["planned_end_date"],
                "status": "completed"
            },

            "overall_evaluation": evaluation["project_score"],

            "team_execution": evaluation["team_score"],

            "individual_contributions": individual_contributions,
            "task_summary": task_summary,
            "important_achievements": important_achievements,

            "objectives_assessment": {
                "score": objectives_score,
                "status": objectives_status,
                "assessment_method": "Leader-provided assessment"
            },

            "risk_and_monitoring": {
                "monitoring_update_count": monitoring_update_count,
                "latest_monitoring_update": monitoring_data,

                "budget_comparison": budget_comparison,

                "risk_prediction_note": (
                    "The original ML risk prediction is separate. "
                    "A predicted-versus-actual comparison is available "
                    "only when prediction results have been saved "
                    "for this project."
                )
            },

            "recommendations": recommendations,

            "completion_notes": data.get("notes"),

            "generated_by": {
                "user_id": user_id
            }
        }

        report_json = json.dumps(
            report,
            ensure_ascii=False
        )

        # Mark project as completed.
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

        # Save achievement report.
        cursor = connection.execute(
            """
            INSERT INTO achievement_reports (
                project_id,
                generated_by,
                report_data_json
            )
            VALUES (?, ?, ?)
            """,
            (
                project_id,
                user_id,
                report_json
            )
        )

        report_id = cursor.lastrowid

        # Mark completion request as approved.
        connection.execute(
            """
            UPDATE completion_requests
            SET status = 'approved',
                reviewed_by = ?,
                review_note = ?,
                reviewed_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            (
                user_id,
                data.get("notes"),
                request_id
            )
        )

        # Record activity.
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
                "completed",
                "project",
                project_id,
                "Leader approved completion and generated achievement report."
            )
        )

        # Notify all project members.
        notify_project_members(
            connection,
            project_id,
            user_id,
            "The project has been completed. The Project Achievement Report is ready.",
            "project_completed",
            "Project completed",
            {
                "report_id": report_id
            },
            f"/projects/{project_id}/achievement-report"
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Completion approved and achievement report generated.",
            "report_id": report_id,
            "report": report
        }), 201

    except ValueError as error:
        connection.rollback()

        return jsonify({
            "status": "error",
            "message": str(error)
        }), 400

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# =========================================================
# 4. LEADER REJECTS PROJECT COMPLETION
# =========================================================

@completion_bp.route(
    "/projects/<int:project_id>/completion-requests/<int:request_id>/reject",
    methods=["POST"]
)
@token_required
def reject_completion_request(project_id, request_id):

    data = request.get_json(silent=True)

    if data is None:
        data = {}

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON."
        }), 400

    if set(data.keys()) - {"review_note"}:
        return jsonify({
            "status": "error",
            "message": "Invalid rejection data."
        }), 400

    review_note = data.get("review_note", "")

    if not isinstance(review_note, str) or len(review_note) > 2000:
        return jsonify({
            "status": "error",
            "message": "Review note must be text with at most 2000 characters."
        }), 400

    if not review_note.strip():
        return jsonify({
            "status": "error",
            "message": "Please include a reason for rejecting the request."
        }), 400

    connection = get_connection()

    try:
        connection.execute("BEGIN IMMEDIATE")
        user_id = g.current_user["id"]

        # Verify project leader.
        membership = is_project_member(
            connection,
            project_id,
            user_id
        )

        if membership is None or membership["role"] != "leader":
            return jsonify({
                "status": "error",
                "message": "Only the project leader can reject completion."
            }), 403

        # Find pending request.
        completion_request = connection.execute(
            """
            SELECT *
            FROM completion_requests
            WHERE id = ?
              AND project_id = ?
              AND status = 'pending'
            """,
            (request_id, project_id)
        ).fetchone()

        if completion_request is None:
            return jsonify({
                "status": "error",
                "message": "Pending completion request not found."
            }), 404

        # Save rejection.
        connection.execute(
            """
            UPDATE completion_requests
            SET status = 'rejected',
                reviewed_by = ?,
                review_note = ?,
                reviewed_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            (
                user_id,
                review_note.strip(),
                request_id
            )
        )

        # Notify requesting member.
        create_notification(
            connection,
            completion_request["requested_by"],
            project_id,
            "Your project completion request was rejected by the leader.",
            "completion_rejected",
            "Completion request rejected",
            {
                "request_id": request_id,
                "review_note": review_note.strip()
            },
            f"/projects/{project_id}/completion-requests"
        )

        # Record activity.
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
                "completion_rejected",
                "completion_request",
                request_id,
                "Leader rejected a project completion request."
            )
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Completion request rejected."
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()
