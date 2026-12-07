
import json
import math
from datetime import date

from flask import Blueprint, request, jsonify, g

from backend.database import get_connection
from backend.auth_routes import token_required


evaluation_bp = Blueprint("evaluation", __name__)


# ==================================================
# COMMON HELPERS
# ==================================================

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


def valid_score(value):
    return (
        not isinstance(value, bool)
        and isinstance(value, (int, float))
        and math.isfinite(value)
        and 0 <= value <= 100
    )


def task_weight(task):
    """Task complexity is used as the contribution weight."""
    return max(1, int(task["complexity"] or 1))


def weighted_average(items):
    """Calculate a weighted average, ignoring missing scores."""
    valid_items = [
        (float(score), float(weight))
        for score, weight in items
        if score is not None and weight > 0
    ]

    if not valid_items:
        return None

    total_weight = sum(weight for _, weight in valid_items)

    return round(
        sum(score * weight for score, weight in valid_items)
        / total_weight,
        2
    )


def get_project_or_error(connection, project_id):
    return connection.execute(
        """
        SELECT *
        FROM projects
        WHERE id = ?
        """,
        (project_id,)
    ).fetchone()


def get_latest_quality_score(connection, project_id):
    """
    Uses the most recent non-null project monitoring quality score.
    Converts the 1-5 rating to a percentage.
    """
    row = connection.execute(
        """
        SELECT quality_score
        FROM project_updates
        WHERE project_id = ?
          AND quality_score IS NOT NULL
        ORDER BY created_at DESC, id DESC
        LIMIT 1
        """,
        (project_id,)
    ).fetchone()

    if row is None:
        return None

    return round((float(row["quality_score"]) / 5) * 100, 2)


def get_latest_assessment(connection, project_id):
    """Reuse the last saved leader assessments."""
    row = connection.execute(
        """
        SELECT
            objectives_score,
            planning_score,
            collaboration_score
        FROM evaluation_snapshots
        WHERE project_id = ?
          AND evaluation_type = 'overall'
        ORDER BY calculated_at DESC, id DESC
        LIMIT 1
        """,
        (project_id,)
    ).fetchone()

    if row is None:
        return {
            "objectives_score": None,
            "planning_score": None,
            "collaboration_score": None
        }

    return dict(row)


def get_project_tasks(connection, project_id):
    return connection.execute(
        """
        SELECT
            t.*,
            u.full_name AS assigned_member_name
        FROM tasks t
        JOIN users u ON u.id = t.assigned_to
        WHERE t.project_id = ?
        ORDER BY t.id
        """,
        (project_id,)
    ).fetchall()


# ==================================================
# INDIVIDUAL AND TEAM EXECUTION SCORING
# ==================================================

def calculate_execution_metrics(tasks):
    """
    Execution score components:

    Task completion: 40%
    Deadline adherence: 25%
    Verified quality: 25%
    Recorded progress: 10%

    Missing information is excluded from the score.
    """

    if not tasks:
        return {
            "task_count": 0,
            "completed_tasks": 0,
            "completion_score": None,
            "deadline_score": None,
            "quality_score": None,
            "progress_score": None,
            "execution_score": None,
            "data_completeness": 0
        }

    today = date.today().isoformat()

    total_weight = 0
    completed_weight = 0
    progress_items = []
    quality_items = []
    deadline_items = []

    completed_count = 0

    for task in tasks:
        weight = task_weight(task)
        total_weight += weight

        progress = float(task["progress"] or 0)
        progress_items.append((progress, weight))

        is_completed = (
            task["status"] == "completed"
            or progress >= 100
        )

        if is_completed:
            completed_count += 1
            completed_weight += weight

        due_date = task["due_date"]

        if due_date:
            completed_at = task["completed_at"]

            if is_completed:
                if completed_at:
                    completed_date = completed_at[:10]

                    deadline_items.append((
                        100 if completed_date <= due_date else 0,
                        weight
                    ))

            elif due_date <= today:
                deadline_items.append((0, weight))

        quality = task["quality_score"]

        if (
            quality is not None
            and task["quality_reviewed_by"] is not None
        ):
            quality_percentage = (
                float(quality) / 5
            ) * 100

            quality_items.append((
                quality_percentage,
                weight
            ))

    completion_score = round(
        (completed_weight / total_weight) * 100,
        2
    )

    progress_score = weighted_average(progress_items)
    deadline_score = weighted_average(deadline_items)
    quality_score = weighted_average(quality_items)

    components = [
        (completion_score, 0.40),
        (deadline_score, 0.25),
        (quality_score, 0.25),
        (progress_score, 0.10)
    ]

    available_components = [
        (score, weight)
        for score, weight in components
        if score is not None
    ]

    available_weight = sum(
        weight for _, weight in available_components
    )

    execution_score = None

    if available_weight > 0:
        execution_score = round(
            sum(
                score * weight
                for score, weight in available_components
            ) / available_weight,
            2
        )

    return {
        "task_count": len(tasks),
        "completed_tasks": completed_count,
        "completion_score": completion_score,
        "deadline_score": deadline_score,
        "quality_score": quality_score,
        "progress_score": progress_score,
        "execution_score": execution_score,
        "data_completeness": round(
            available_weight * 100, 2
        )
    }


def calculate_individual_scores(connection, project_id):
    members = connection.execute(
        """
        SELECT
            u.id,
            u.full_name,
            u.email,
            pm.role
        FROM project_members pm
        JOIN users u ON u.id = pm.user_id
        WHERE pm.project_id = ?
        ORDER BY
            CASE WHEN pm.role = 'leader' THEN 0 ELSE 1 END,
            u.full_name
        """,
        (project_id,)
    ).fetchall()

    all_tasks = get_project_tasks(connection, project_id)

    results = []

    for member in members:
        member_tasks = [
            task for task in all_tasks
            if task["assigned_to"] == member["id"]
        ]

        metrics = calculate_execution_metrics(member_tasks)

        results.append({
            "user_id": member["id"],
            "full_name": member["full_name"],
            "email": member["email"],
            "role": member["role"],
            **metrics
        })

    return results


def calculate_team_score(connection, project_id):
    tasks = get_project_tasks(connection, project_id)
    return calculate_execution_metrics(tasks)


# ==================================================
# OVERALL PROJECT SCORE
# ==================================================

def calculate_overall_score(
    objectives_score,
    planning_score,
    execution_score,
    final_quality_score,
    collaboration_score
):
    """
    Overall project score:

    Objectives and idea: 15%
    Planning and feasibility: 15%
    Execution: 40%
    Final quality and outcomes: 20%
    Collaboration: 10%

    Missing categories contribute no earned points and reduce data
    completeness. Partial scores remain explicitly provisional.
    """

    components = [
        ("objectives_score", objectives_score, 0.15),
        ("planning_score", planning_score, 0.15),
        ("execution_score", execution_score, 0.40),
        ("final_quality_score", final_quality_score, 0.20),
        ("collaboration_score", collaboration_score, 0.10)
    ]

    available = [
        (name, float(score), weight)
        for name, score, weight in components
        if score is not None
    ]

    available_weight = sum(
        weight for _, _, weight in available
    )

    overall_score = (
        round(sum(score * weight for _, score, weight in available), 2)
        if available_weight > 0
        else None
    )

    return {
        "overall_score": overall_score,
        "data_completeness": round(
            available_weight * 100, 2
        ),
        "provisional": available_weight < 1.0,
        "components": {
            name: score
            for name, score, _ in components
        },
        "weights": {
            "objectives_score": 15,
            "planning_score": 15,
            "execution_score": 40,
            "final_quality_score": 20,
            "collaboration_score": 10
        },
        "explanations": {
            "objectives_score": (
                "Leader assessment of achieved project objectives (0-100)."
            ),
            "planning_score": (
                "Leader assessment of the recorded project plan and feasibility "
                "(0-100)."
            ),
            "execution_score": (
                "Task execution calculated from complexity-weighted completion "
                "(40%), deadline adherence (25%), reviewed task quality (25%), "
                "and recorded progress (10%). Unavailable task measures are "
                "excluded and reported in execution data completeness."
            ),
            "final_quality_score": (
                "Latest recorded project monitoring quality rating, converted "
                "from 1-5 to 0-100."
            ),
            "collaboration_score": (
                "Leader assessment of team collaboration (0-100)."
            ),
            "overall_score": (
                "Fixed weighted sum using Objectives 15%, Planning 15%, "
                "Execution 40%, Final Quality 20%, and Collaboration 10%. "
                "Unrecorded categories add no points; data completeness shows "
                "the available weight and partial results are provisional."
            )
        }
    }


# ==================================================
# SAVE EVALUATION SNAPSHOTS
# ==================================================

def save_snapshot(
    connection,
    project_id,
    evaluation_type,
    calculated_by,
    user_id=None,
    metrics=None,
    overall=None,
    notes=None
):
    """
    Save individual, team and overall evaluation snapshots.

    For overall snapshots, execution and final quality are
    taken from the overall evaluation components.
    """

    metrics = metrics or {}
    overall = overall or {}
    components = overall.get("components", {})

    connection.execute(
        """
        INSERT INTO evaluation_snapshots (
            project_id,
            evaluation_type,
            user_id,
            completion_score,
            deadline_score,
            quality_score,
            execution_score,
            objectives_score,
            planning_score,
            collaboration_score,
            overall_score,
            data_completeness,
            notes,
            calculated_by
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            project_id,
            evaluation_type,
            user_id,
            metrics.get("completion_score"),
            metrics.get("deadline_score"),
            components.get(
                "final_quality_score",
                metrics.get("quality_score")
            ),
            components.get(
                "execution_score",
                metrics.get("execution_score")
            ),
            components.get("objectives_score"),
            components.get("planning_score"),
            components.get("collaboration_score"),
            overall.get("overall_score"),
            overall.get(
                "data_completeness",
                metrics.get("data_completeness")
            ),
            notes,
            calculated_by
        )
    )


def perform_evaluation(
    connection,
    project_id,
    calculated_by,
    submitted_data=None
):
    submitted_data = submitted_data or {}

    individuals = calculate_individual_scores(
        connection, project_id
    )

    team = calculate_team_score(
        connection, project_id
    )

    previous = get_latest_assessment(
        connection, project_id
    )

    assessment_fields = [
        "objectives_score",
        "planning_score",
        "collaboration_score"
    ]

    assessments = {}

    for field in assessment_fields:
        value = submitted_data.get(field)

        if field in submitted_data:
            if value is not None and not valid_score(value):
                raise ValueError(
                    f"{field} must be a number between 0 and 100."
                )

            assessments[field] = (
                round(float(value), 2)
                if value is not None else None
            )
        else:
            assessments[field] = previous.get(field)

    final_quality_score = get_latest_quality_score(
        connection, project_id
    )

    overall = calculate_overall_score(
        assessments["objectives_score"],
        assessments["planning_score"],
        team["execution_score"],
        final_quality_score,
        assessments["collaboration_score"]
    )

    overall["components"]["final_quality_score"] = (
        final_quality_score
    )

    overall["components"]["execution_score"] = (
        team["execution_score"]
    )

    # Save individual evaluation snapshots.
    for individual in individuals:
        save_snapshot(
            connection,
            project_id,
            "individual",
            calculated_by,
            user_id=individual["user_id"],
            metrics=individual,
            notes="Individual task execution evaluation"
        )

    # Save team evaluation snapshot.
    save_snapshot(
        connection,
        project_id,
        "team",
        calculated_by,
        metrics=team,
        notes="Overall team execution evaluation"
    )

    # Save overall project evaluation snapshot.
    save_snapshot(
        connection,
        project_id,
        "overall",
        calculated_by,
        overall=overall,
        notes=submitted_data.get("notes")
    )

    return {
        "individual_scores": individuals,
        "team_score": team,
        "project_score": overall
    }


# ==================================================
# RECOMMENDATIONS FOR THE FINAL REPORT
# ==================================================

def generate_recommendations(evaluation, monitoring):
    recommendations = []

    team = evaluation["team_score"]
    project = evaluation["project_score"]

    if team["execution_score"] is None:
        recommendations.append(
            "Record project tasks and progress before evaluating execution."
        )
    else:
        if team["completion_score"] < 70:
            recommendations.append(
                "Improve task completion by reviewing unfinished work "
                "and assigning clear responsibilities."
            )

        if (
            team["deadline_score"] is not None
            and team["deadline_score"] < 70
        ):
            recommendations.append(
                "Review overdue tasks and improve deadline planning."
            )

        if team["quality_score"] is None:
            recommendations.append(
                "The project leader should review completed task quality."
            )
        elif team["quality_score"] < 70:
            recommendations.append(
                "Improve task quality through reviews and testing."
            )

    components = project["components"]

    if components["objectives_score"] is None:
        recommendations.append(
            "Record a leader assessment of project objectives."
        )
    elif components["objectives_score"] < 70:
        recommendations.append(
            "Review the project objectives and identify incomplete outcomes."
        )

    if components["planning_score"] is None:
        recommendations.append(
            "Record a leader assessment of project planning and feasibility."
        )
    elif components["planning_score"] < 70:
        recommendations.append(
            "Review project scope, schedule and budget planning."
        )

    if components["collaboration_score"] is None:
        recommendations.append(
            "Record a leader assessment of team collaboration."
        )
    elif components["collaboration_score"] < 70:
        recommendations.append(
            "Improve communication and coordination among team members."
        )

    if monitoring:
        delay = monitoring["schedule_delay_days"]

        if delay is not None and delay > 0:
            recommendations.append(
                "Review the causes of schedule delays and adjust future plans."
            )

    if not recommendations:
        recommendations.append(
            "Continue monitoring project quality, deadlines and team performance."
        )

    return recommendations


# ==================================================
# 1. UPDATE PROJECT OBJECTIVES AND PLANNING DETAILS
# ==================================================

@evaluation_bp.route(
    "/projects/<int:project_id>/complete",
    methods=["POST"]
)
@token_required
def complete_project(project_id):
    return jsonify({
        "status": "error",
        "message": (
            "Direct project completion is disabled. "
            "A team member must submit a completion request "
            "and the project leader must approve it."
        ),
        "request_endpoint": (
            f"/projects/{project_id}/completion-requests"
        )
    }), 409
@token_required
def update_project_planning(project_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict) or not data:
        return jsonify({
            "status": "error",
            "message": "Please provide valid planning information."
        }), 400

    allowed_fields = {
        "objectives",
        "scope",
        "planned_budget",
        "planned_duration_months",
        "planned_start_date",
        "planned_end_date"
    }

    if not set(data.keys()).issubset(allowed_fields):
        return jsonify({
            "status": "error",
            "message": "One or more planning fields are not allowed."
        }), 400

    for field in ["objectives", "scope"]:
        if field in data:
            value = data[field]

            if value is not None and (
                not isinstance(value, str) or len(value) > 5000
            ):
                return jsonify({
                    "status": "error",
                    "message": f"{field} must be text with at most 5000 characters."
                }), 400

    for field in ["planned_budget", "planned_duration_months"]:
        if field in data and data[field] is not None:
            value = data[field]

            if (
                isinstance(value, bool)
                or not isinstance(value, (int, float))
                or not math.isfinite(value)
                or value < 0
            ):
                return jsonify({
                    "status": "error",
                    "message": f"{field} must be a valid non-negative number."
                }), 400

            if field == "planned_duration_months" and value <= 0:
                return jsonify({
                    "status": "error",
                    "message": "Planned duration must be greater than zero."
                }), 400

    for field in ["planned_start_date", "planned_end_date"]:
        if field in data and data[field] is not None:
            value = data[field]

            if not isinstance(value, str):
                return jsonify({
                    "status": "error",
                    "message": f"{field} must use YYYY-MM-DD."
                }), 400

            try:
                if date.fromisoformat(value).isoformat() != value:
                    raise ValueError
            except ValueError:
                return jsonify({
                    "status": "error",
                    "message": f"Invalid {field}. Use YYYY-MM-DD."
                }), 400

    start_date = data.get("planned_start_date")
    end_date = data.get("planned_end_date")

    if start_date and end_date and end_date < start_date:
        return jsonify({
            "status": "error",
            "message": "Planned end date cannot be before planned start date."
        }), 400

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

        if membership["role"] != "leader":
            return jsonify({
                "status": "error",
                "message": "Only the project leader can update planning details."
            }), 403

        project = get_project_or_error(connection, project_id)

        if project is None:
            return jsonify({
                "status": "error",
                "message": "Project not found."
            }), 404

        if project["status"] == "completed":
            return jsonify({
                "status": "error",
                "message": "A completed project cannot be modified."
            }), 409

        assignments = ", ".join(
            f"{field} = ?" for field in data
        )

        values = []

        for field, value in data.items():
            if isinstance(value, str):
                value = value.strip()
            values.append(value)

        values.append(project_id)

        connection.execute(
            f"""
            UPDATE projects
            SET {assignments},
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
                project_id,
                g.current_user["id"],
                "updated",
                "project",
                project_id,
                "Updated project objectives and planning details"
            )
        )

        updated_project = get_project_or_error(
            connection, project_id
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project planning details updated successfully.",
            "project": dict(updated_project)
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# ==================================================
# 2. CALCULATE INDIVIDUAL, TEAM AND PROJECT SCORES
# ==================================================

@evaluation_bp.route(
    "/projects/<int:project_id>/evaluation/calculate",
    methods=["POST"]
)
@token_required
def calculate_project_evaluation(project_id):

    data = request.get_json(silent=True)

    if data is None:
        data = {}

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid JSON data."
        }), 400

    allowed_fields = {
        "objectives_score",
        "planning_score",
        "collaboration_score",
        "notes"
    }

    if not set(data.keys()).issubset(allowed_fields):
        return jsonify({
            "status": "error",
            "message": "Invalid evaluation field provided."
        }), 400

    if "notes" in data:
        if not isinstance(data["notes"], str) or len(data["notes"]) > 2000:
            return jsonify({
                "status": "error",
                "message": "Evaluation notes must be text with at most 2000 characters."
            }), 400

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

        if membership["role"] != "leader":
            return jsonify({
                "status": "error",
                "message": "Only the project leader can calculate and save evaluations."
            }), 403

        project = get_project_or_error(connection, project_id)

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

        evaluation = perform_evaluation(
            connection,
            project_id,
            g.current_user["id"],
            data
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project evaluation calculated and saved successfully.",
            "evaluation": evaluation
        }), 200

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


# ==================================================
# 3. GET LATEST EVALUATION
# ==================================================

@evaluation_bp.route(
    "/projects/<int:project_id>/evaluation",
    methods=["GET"]
)
@token_required
def get_project_evaluation(project_id):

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

        project = get_project_or_error(connection, project_id)

        if project is None:
            return jsonify({
                "status": "error",
                "message": "Project not found."
            }), 404

        latest = connection.execute(
            """
            SELECT *
            FROM evaluation_snapshots
            WHERE project_id = ?
              AND evaluation_type = 'overall'
            ORDER BY calculated_at DESC, id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        if latest is None:
            return jsonify({
                "status": "success",
                "message": "No evaluation has been calculated yet.",
                "evaluation": None
            }), 200

        individual_rows = connection.execute(
            """
            SELECT *
            FROM evaluation_snapshots
            WHERE project_id = ?
              AND evaluation_type = 'individual'
            ORDER BY calculated_at DESC, id DESC
            """,
            (project_id,)
        ).fetchall()

        latest_individuals = {}

        for row in individual_rows:
            if row["user_id"] not in latest_individuals:
                latest_individuals[row["user_id"]] = dict(row)

        team = connection.execute(
            """
            SELECT *
            FROM evaluation_snapshots
            WHERE project_id = ?
              AND evaluation_type = 'team'
            ORDER BY calculated_at DESC, id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        components = {
            "objectives_score": latest["objectives_score"],
            "planning_score": latest["planning_score"],
            "execution_score": latest["execution_score"],
            "final_quality_score": latest["quality_score"],
            "collaboration_score": latest["collaboration_score"]
        }
        data_completeness = latest["data_completeness"] or 0
        project_score = {
            "overall_score": latest["overall_score"],
            "data_completeness": data_completeness,
            "provisional": data_completeness < 100,
            "components": components,
            "weights": {
                "objectives_score": 15,
                "planning_score": 15,
                "execution_score": 40,
                "final_quality_score": 20,
                "collaboration_score": 10
            },
            "explanations": calculate_overall_score(
                components["objectives_score"],
                components["planning_score"],
                components["execution_score"],
                components["final_quality_score"],
                components["collaboration_score"]
            )["explanations"],
            "calculated_at": latest["calculated_at"],
            "notes": latest["notes"]
        }

        return jsonify({
            "status": "success",
            "evaluation": {
                "project_score": project_score,
                "team_score": dict(team) if team else None,
                "individual_scores": list(
                    latest_individuals.values()
                )
            }
        }), 200

    finally:
        connection.close()


# ==================================================
# 4. GET EVALUATION HISTORY
# ==================================================

@evaluation_bp.route(
    "/projects/<int:project_id>/evaluation/history",
    methods=["GET"]
)
@token_required
def get_evaluation_history(project_id):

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

        snapshots = connection.execute(
            """
            SELECT
                es.*,
                u.full_name AS calculated_by_name
            FROM evaluation_snapshots es
            JOIN users u ON u.id = es.calculated_by
            WHERE es.project_id = ?
            ORDER BY es.calculated_at DESC, es.id DESC
            """,
            (project_id,)
        ).fetchall()

        return jsonify({
            "status": "success",
            "count": len(snapshots),
            "history": [dict(row) for row in snapshots]
        }), 200

    finally:
        connection.close()


# ==================================================
# 5. COMPLETE PROJECT AND GENERATE ACHIEVEMENT REPORT
# ==================================================

@evaluation_bp.route(
    "/projects/<int:project_id>/achievement-report",
    methods=["GET"]
)
@token_required
def get_achievement_report(project_id):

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

        report = connection.execute(
            """
            SELECT
                ar.id,
                ar.project_id,
                ar.generated_by,
                ar.report_data_json,
                ar.generated_at,
                u.full_name AS generated_by_name
            FROM achievement_reports ar
            JOIN users u ON u.id = ar.generated_by
            WHERE ar.project_id = ?
            ORDER BY ar.generated_at DESC, ar.id DESC
            LIMIT 1
            """,
            (project_id,)
        ).fetchone()

        if report is None:
            return jsonify({
                "status": "success",
                "message": "No achievement report has been generated yet.",
                "report": None
            }), 200

        report_data = dict(report)
        report_data["report"] = json.loads(
            report_data.pop("report_data_json")
        )

        return jsonify({
            "status": "success",
            "report": report_data
        }), 200

    finally:
        connection.close()
