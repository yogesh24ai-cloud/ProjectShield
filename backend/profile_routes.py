
import json

from flask import Blueprint, request, jsonify, g

from backend.database import get_connection
from backend.auth_routes import token_required
from backend.project_service import analyze_project
from backend.ml_schema import (
    ML_FEATURE_NAMES,
    invalid_ml_features,
    missing_ml_features,
    normalize_ml_features,
)


profile_bp = Blueprint("profile", __name__)


# =========================================================
# COMMON HELPERS
# =========================================================

def to_json(value, fallback=None):
    if fallback is None:
        fallback = {}

    if value is None or value == "":
        return fallback

    try:
        return json.loads(value)
    except (TypeError, ValueError):
        return fallback


def json_value(value):
    return json.dumps(value, ensure_ascii=False)


def get_project_access(connection, project_id, user_id):
    return connection.execute(
        """
        SELECT role
        FROM project_members
        WHERE project_id = ? AND user_id = ?
        """,
        (project_id, user_id),
    ).fetchone()


def get_saved_profile(connection, project_id):
    return connection.execute(
        """
        SELECT *
        FROM project_profiles
        WHERE project_id = ?
        """,
        (project_id,),
    ).fetchone()


def get_questionnaire_answers(connection, project_id):
    rows = connection.execute(
        """
        SELECT question_id, answer_json
        FROM questionnaire_responses
        WHERE project_id = ?
        """,
        (project_id,),
    ).fetchall()

    return {
        row["question_id"]: to_json(row["answer_json"], None)
        for row in rows
    }


def detect_domain(profile):
    """
    Rule-based domain detection.
    This is transparent keyword matching, not an LLM-generated result.
    """

    text = " ".join([
        str(profile.get("idea", "")),
        str(profile.get("domain", "")),
        str(profile.get("project_type", "")),
        str(profile.get("requirements", "")),
        str(profile.get("objectives", "")),
    ]).lower()

    domain_rules = [
        (
            "Healthcare",
            ["healthcare", "hospital", "patient", "medical", "clinical", "diagnosis"]
        ),
        (
            "AI/ML",
            ["machine learning", "artificial intelligence", "deep learning",
             "neural network", "prediction model", "computer vision", "nlp"]
        ),
        (
            "E-commerce",
            ["e-commerce", "ecommerce", "online shopping", "shopping cart",
             "payment gateway", "inventory", "orders"]
        ),
        (
            "IoT and Agriculture",
            ["iot", "sensor", "smart farming", "agriculture", "irrigation",
             "soil moisture", "embedded"]
        ),
        (
            "Education",
            ["education", "college", "university", "student", "learning management",
             "attendance", "course management"]
        ),
        (
            "Finance",
            ["finance", "banking", "bank", "transaction", "accounting",
             "financial", "payment"]
        ),
        (
            "Cybersecurity",
            ["cybersecurity", "cyber security", "encryption", "threat detection",
             "intrusion", "network security"]
        ),
        (
            "Web and Software",
            ["website", "web application", "mobile application", "software",
             "dashboard", "management system", "application"]
        ),
    ]

    for domain, keywords in domain_rules:
        if any(keyword in text for keyword in keywords):
            return domain

    return profile.get("domain") or "General Software"


# =========================================================
# ADAPTIVE QUESTION GENERATION
# =========================================================

def build_questions(profile, answers):
    """Return a beginner-friendly 16-question questionnaire.

    The question count and IDs stay stable so saved responses remain compatible.
    A few prompts adapt to the detected project domain without changing ML inputs.
    """
    domain = detect_domain(profile)
    project_type = str(profile.get("project_type", "")).lower()

    hardware = any(word in f"{domain} {project_type}" for word in ("hardware", "iot", "embedded"))
    research = any(word in f"{domain} {project_type}" for word in ("research", "academic"))
    software = not hardware and not research

    questions = [
        {
            "id": "project_name",
            "text": "What is your project name?",
            "category": "Basic Project Details",
            "type": "text",
            "required": True,
        },
        {
            "id": "project_kind",
            "text": "What type of project are you doing?",
            "category": "Basic Project Details",
            "type": "choice",
            "options": ["Software", "Hardware", "Research", "Other"],
            "required": True,
        },
        {
            "id": "project_about",
            "text": "What is your project about?",
            "category": "Basic Project Details",
            "type": "text",
            "required": True,
        },
        {
            "id": "project_goal",
            "text": "What is the main goal of your project?",
            "category": "Basic Project Details",
            "type": "text",
            "required": True,
        },
        {
            "id": "team_size",
            "text": "How many people are working on this project?",
            "category": "Basic Project Details",
            "type": "number",
            "required": True,
        },
        {
            "id": "planned_duration",
            "text": "How long do you think it will take to complete your project?",
            "category": "Project Planning",
            "type": "choice",
            "options": ["1–3 months", "3–6 months", "6–12 months", "More than a year"],
            "required": True,
        },
        {
            "id": "steps_planned",
            "text": "Have you planned the steps needed to complete the project?",
            "category": "Project Planning",
            "type": "choice",
            "options": ["Yes", "Partly", "No"],
            "required": True,
        },
        {
            "id": "resources_available",
            "text": (
                "Do you have the tools, software or equipment needed?"
                if software else
                "Do you have the components, equipment or resources needed?"
                if hardware else
                "Do you have access to the information and resources needed?"
            ),
            "category": "Project Planning",
            "type": "choice",
            "options": ["Yes", "Partly", "No"],
            "required": True,
        },
        {
            "id": "team_roles_clear",
            "text": "Does everyone in your team know what they need to do?",
            "category": "Project Planning",
            "type": "choice",
            "options": ["Yes", "Partly", "No"],
            "required": True,
        },
        {
            "id": "completion_confidence",
            "text": "How confident are you about completing this project?",
            "category": "Possible Difficulties",
            "type": "choice",
            "options": ["Very confident", "Somewhat confident", "Not confident"],
            "required": True,
        },
        {
            "id": "technical_difficulties",
            "text": (
                "Do you think you might face programming or software difficulties?"
                if software else
                "Do you think you might face hardware or equipment difficulties?"
                if hardware else
                "Do you think you might face research or information-gathering difficulties?"
            ),
            "category": "Possible Difficulties",
            "type": "choice",
            "options": ["Yes", "Maybe", "No"],
            "required": True,
        },
        {
            "id": "external_dependencies",
            "text": "Is your project dependent on anything outside your team's control?",
            "category": "Possible Difficulties",
            "type": "choice",
            "options": ["Yes", "Maybe", "No"],
            "required": True,
        },
        {
            "id": "requirements_change",
            "text": "Do you think your project requirements might change later?",
            "category": "Possible Difficulties",
            "type": "choice",
            "options": ["Yes", "Maybe", "No"],
            "required": True,
        },
        {
            "id": "team_time",
            "text": "Does your team have enough time to complete the project?",
            "category": "Possible Difficulties",
            "type": "choice",
            "options": ["Yes", "Maybe", "No"],
            "required": True,
        },
        {
            "id": "team_communication",
            "text": "Does your team communicate regularly?",
            "category": "Team Coordination",
            "type": "choice",
            "options": ["Yes", "Sometimes", "No"],
            "required": True,
        },
        {
            "id": "tasks_on_time",
            "text": "Can your team members complete their assigned work on time?",
            "category": "Team Coordination",
            "type": "choice",
            "options": ["Yes", "Sometimes", "No"],
            "required": True,
        },
    ]

    return domain, questions

# =========================================================
# 1. GET PROJECT PROFILE
# =========================================================

@profile_bp.route(
    "/projects/<int:project_id>/profile",
    methods=["GET"]
)
@token_required
def get_project_profile(project_id):
    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        project = connection.execute(
            """
            SELECT id, name, description, idea, domain,
                   information_completeness
            FROM projects
            WHERE id = ?
            """,
            (project_id,),
        ).fetchone()

        if not project:
            return jsonify({
                "status": "error",
                "message": "Project not found."
            }), 404

        saved = get_saved_profile(connection, project_id)

        if saved:
            profile = {
                "idea": saved["idea"] or "",
                "domain": saved["domain"] or "",
                "project_type": saved["project_type"] or "",
                "objectives": to_json(saved["objectives_json"], []),
                "requirements": to_json(saved["requirements_json"], []),
                "resources": to_json(saved["resources_json"], []),
                "feasibility": to_json(saved["feasibility_json"], []),
                "risks": to_json(saved["risks_json"], []),
                "expected_outcomes": to_json(
                    saved["expected_outcomes_json"], []
                ),
                "ml_features": to_json(saved["ml_features_json"], {}),
                "information_completeness": saved["information_completeness"],
            }
        else:
            profile = {
                "idea": project["idea"] or project["description"] or "",
                "domain": project["domain"] or "",
                "project_type": "",
                "objectives": [],
                "requirements": [],
                "resources": [],
                "feasibility": [],
                "risks": [],
                "expected_outcomes": [],
                "ml_features": {},
                "information_completeness":
                    project["information_completeness"] or 0,
            }

        profile["detected_domain"] = detect_domain(profile)

        return jsonify({
            "status": "success",
            "profile": profile,
        }), 200

    finally:
        connection.close()


# =========================================================
# 2. SAVE PROJECT PROFILE
# =========================================================

@profile_bp.route(
    "/projects/<int:project_id>/profile",
    methods=["PUT"]
)
@token_required
def save_project_profile(project_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide valid profile information."
        }), 400

    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        project = connection.execute(
            "SELECT id FROM projects WHERE id = ?",
            (project_id,),
        ).fetchone()

        if not project:
            return jsonify({
                "status": "error",
                "message": "Project not found."
            }), 404

        existing = get_saved_profile(connection, project_id)

        def value(key, old_key=None, default=None):
            if key in data:
                return data[key]

            if existing and old_key:
                return to_json(existing[old_key], default)

            return default

        idea = str(data.get("idea", existing["idea"] if existing else "") or "")
        domain = str(data.get("domain", existing["domain"] if existing else "") or "")
        project_type = str(
            data.get(
                "project_type",
                existing["project_type"] if existing else ""
            ) or ""
        )

        objectives = data.get(
            "objectives",
            to_json(existing["objectives_json"], []) if existing else []
        )
        requirements = data.get(
            "requirements",
            to_json(existing["requirements_json"], []) if existing else []
        )
        resources = data.get(
            "resources",
            to_json(existing["resources_json"], []) if existing else []
        )
        feasibility = data.get(
            "feasibility",
            to_json(existing["feasibility_json"], []) if existing else []
        )
        risks = data.get(
            "risks",
            to_json(existing["risks_json"], []) if existing else []
        )
        outcomes = data.get(
            "expected_outcomes",
            to_json(existing["expected_outcomes_json"], []) if existing else []
        )
        ml_features = data.get(
            "ml_features",
            to_json(existing["ml_features_json"], {}) if existing else {}
        )

        if not isinstance(ml_features, dict):
            return jsonify({
                "status": "error",
                "message": "ML features must be provided as an object."
            }), 400

        profile = {
            "idea": idea,
            "domain": domain,
            "project_type": project_type,
            "objectives": objectives,
            "requirements": requirements,
            "resources": resources,
            "feasibility": feasibility,
            "risks": risks,
            "expected_outcomes": outcomes,
            "ml_features": ml_features,
        }

        detected_domain = detect_domain(profile)

        profile["detected_domain"] = detected_domain

        connection.execute(
            """
            INSERT INTO project_profiles (
                project_id, idea, domain, project_type,
                objectives_json, requirements_json, resources_json,
                feasibility_json, risks_json, expected_outcomes_json,
                profile_json, ml_features_json,
                information_completeness, updated_by
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)
            ON CONFLICT(project_id) DO UPDATE SET
                idea = excluded.idea,
                domain = excluded.domain,
                project_type = excluded.project_type,
                objectives_json = excluded.objectives_json,
                requirements_json = excluded.requirements_json,
                resources_json = excluded.resources_json,
                feasibility_json = excluded.feasibility_json,
                risks_json = excluded.risks_json,
                expected_outcomes_json = excluded.expected_outcomes_json,
                profile_json = excluded.profile_json,
                ml_features_json = excluded.ml_features_json,
                updated_by = excluded.updated_by,
                updated_at = CURRENT_TIMESTAMP
            """,
            (
                project_id,
                idea,
                detected_domain,
                project_type,
                json_value(objectives),
                json_value(requirements),
                json_value(resources),
                json_value(feasibility),
                json_value(risks),
                json_value(outcomes),
                json_value(profile),
                json_value(ml_features),
                user_id,
            ),
        )

        connection.execute(
            """
            UPDATE projects
            SET idea = ?, domain = ?, updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            (idea, detected_domain, project_id),
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project profile saved successfully.",
            "profile": profile,
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# =========================================================
# 3. GET ADAPTIVE QUESTIONNAIRE
# =========================================================

@profile_bp.route(
    "/projects/<int:project_id>/questionnaire",
    methods=["GET"]
)
@token_required
def get_adaptive_questionnaire(project_id):
    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        saved = get_saved_profile(connection, project_id)

        profile = {}

        if saved:
            profile = {
                "idea": saved["idea"] or "",
                "domain": saved["domain"] or "",
                "project_type": saved["project_type"] or "",
                "objectives": to_json(saved["objectives_json"], []),
                "requirements": to_json(saved["requirements_json"], []),
            }

        answers = get_questionnaire_answers(connection, project_id)

        domain, questions = build_questions(profile, answers)

        return jsonify({
            "status": "success",
            "domain": domain,
            "questions": questions,
            "answers": answers,
        }), 200

    finally:
        connection.close()


# =========================================================
# 4. SAVE ADAPTIVE QUESTIONNAIRE ANSWERS
# =========================================================

@profile_bp.route(
    "/projects/<int:project_id>/questionnaire",
    methods=["PUT"]
)
@token_required
def save_adaptive_questionnaire(project_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "status": "error",
            "message": "Please provide questionnaire answers."
        }), 400

    answers = data.get("answers")

    if not isinstance(answers, dict):
        return jsonify({
            "status": "error",
            "message": "Answers must be provided as an object."
        }), 400

    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        saved = get_saved_profile(connection, project_id)

        profile = {}

        if saved:
            profile = {
                "idea": saved["idea"] or "",
                "domain": saved["domain"] or "",
                "project_type": saved["project_type"] or "",
                "objectives": to_json(saved["objectives_json"], []),
                "requirements": to_json(saved["requirements_json"], []),
            }

        old_answers = get_questionnaire_answers(connection, project_id)
        combined_answers = {**old_answers, **answers}

        domain, questions = build_questions(profile, combined_answers)

        valid_questions = {
            question["id"]: question
            for question in questions
        }

        for question_id, answer in answers.items():
            question = valid_questions.get(question_id)

            if not question:
                continue

            connection.execute(
                """
                INSERT INTO questionnaire_responses (
                    project_id, question_id, question_text,
                    answer_json, domain, question_category, updated_by
                )
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(project_id, question_id) DO UPDATE SET
                    question_text = excluded.question_text,
                    answer_json = excluded.answer_json,
                    domain = excluded.domain,
                    question_category = excluded.question_category,
                    updated_by = excluded.updated_by,
                    updated_at = CURRENT_TIMESTAMP
                """,
                (
                    project_id,
                    question_id,
                    question["text"],
                    json_value(answer),
                    domain,
                    question["category"],
                    user_id,
                ),
            )

        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Questionnaire answers saved successfully.",
            "saved_count": len(answers),
        }), 200

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# =========================================================
# 5. PROJECT INFORMATION COMPLETENESS
# =========================================================

@profile_bp.route(
    "/projects/<int:project_id>/completeness",
    methods=["GET"]
)
@token_required
def get_project_completeness(project_id):
    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        saved = get_saved_profile(connection, project_id)

        if not saved:
            return jsonify({
                "status": "success",
                "information_completeness": 0,
                "completed_items": 0,
                "total_items": 10,
                "profile_completeness": 0,
                "questionnaire_completeness": 0,
                "answered_required_questions": 0,
                "required_question_count": 0,
                "missing_required_questions": [],
                "ml_feature_completeness": 0,
                "completed_ml_features": 0,
                "total_ml_features": len(ML_FEATURE_NAMES),
                "missing_ml_features": list(ML_FEATURE_NAMES),
                "missing_items": [
                    "Project idea",
                    "Project domain",
                    "Project type",
                    "Objectives",
                    "Requirements",
                    "Resources",
                    "Feasibility",
                    "Risks",
                    "Expected outcomes",
                    "Adaptive questionnaire",
                ],
            }), 200

        checks = {
            "Project idea": bool(saved["idea"]),
            "Project domain": bool(saved["domain"]),
            "Project type": bool(saved["project_type"]),
            "Objectives": bool(to_json(saved["objectives_json"], [])),
            "Requirements": bool(to_json(saved["requirements_json"], [])),
            "Resources": bool(to_json(saved["resources_json"], [])),
            "Feasibility": bool(to_json(saved["feasibility_json"], [])),
            "Risks": bool(to_json(saved["risks_json"], [])),
            "Expected outcomes": bool(
                to_json(saved["expected_outcomes_json"], [])
            ),
        }

        answers = get_questionnaire_answers(connection, project_id)

        profile = {
            "idea": saved["idea"] or "",
            "domain": saved["domain"] or "",
            "project_type": saved["project_type"] or "",
        }

        _, questions = build_questions(profile, answers)

        required_questions = [
            question for question in questions
            if question.get("required")
        ]

        answered_questions = [
            question for question in required_questions
            if answers.get(question["id"]) not in (None, "", [], {})
        ]

        questionnaire_complete = (
            len(required_questions) > 0
            and len(answered_questions) == len(required_questions)
        )

        checks["Adaptive questionnaire"] = questionnaire_complete

        profile_checks = list(checks.values())
        profile_completed = sum(profile_checks)
        profile_total = len(profile_checks)

        answered_question_ids = {
            question["id"]
            for question in required_questions
            if answers.get(question["id"]) not in (None, "", [], {})
        }
        questionnaire_answered = len(answered_question_ids)
        questionnaire_total = len(required_questions)
        questionnaire_percentage = (
            round(questionnaire_answered / questionnaire_total * 100, 2)
            if questionnaire_total
            else 0
        )

        missing = [
            label for label, complete in checks.items()
            if not complete
        ]

        if not questionnaire_complete:
            missing.append("Adaptive questionnaire")

        completed = profile_completed + int(questionnaire_complete)
        total = profile_total + 1
        percentage = round((completed / total) * 100, 2)

        ml_features = to_json(saved["ml_features_json"], {})
        missing_ml = missing_ml_features(ml_features)
        ml_completed = len(ML_FEATURE_NAMES) - len(missing_ml)
        ml_percentage = round(
            ml_completed / len(ML_FEATURE_NAMES) * 100,
            2,
        )

        connection.execute(
            """
            UPDATE project_profiles
            SET information_completeness = ?
            WHERE project_id = ?
            """,
            (percentage, project_id),
        )
        connection.execute(
            """
            UPDATE projects
            SET information_completeness = ?
            WHERE id = ?
            """,
            (percentage, project_id),
        )

        connection.commit()

        return jsonify({
            "status": "success",
            "information_completeness": percentage,
            "completed_items": completed,
            "total_items": total,
            "missing_items": missing,
            "profile_completeness": round(
                profile_completed / profile_total * 100,
                2,
            ),
            "questionnaire_completeness": questionnaire_percentage,
            "answered_required_questions": questionnaire_answered,
            "required_question_count": questionnaire_total,
            "missing_required_questions": [
                question["text"]
                for question in required_questions
                if question["id"] not in answered_question_ids
            ],
            "ml_feature_completeness": ml_percentage,
            "completed_ml_features": ml_completed,
            "total_ml_features": len(ML_FEATURE_NAMES),
            "missing_ml_features": missing_ml,
        }), 200

    finally:
        connection.close()


# =========================================================
# 6. ANALYZE SAVED PROJECT
# =========================================================

@profile_bp.route(
    "/projects/<int:project_id>/analyze",
    methods=["POST"]
)
@token_required
def analyze_saved_project(project_id):
    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        saved = get_saved_profile(connection, project_id)

        if not saved:
            return jsonify({
                "status": "error",
                "message": "Please save the project profile before analysis."
            }), 400

        ml_features = to_json(saved["ml_features_json"], {})

        missing = missing_ml_features(ml_features)

        if missing:
            return jsonify({
                "status": "error",
                "message": (
                    "The project profile does not yet contain all "
                    "23 machine-learning features. Complete the missing "
                    "project planning information before risk analysis."
                ),
                "missing_ml_features": missing,
            }), 400

        invalid = invalid_ml_features(ml_features)
        if invalid:
            return jsonify({
                "status": "error",
                "message": (
                    "Some machine-learning inputs have invalid values. "
                    "Review the highlighted project planning fields."
                ),
                "invalid_ml_features": invalid,
            }), 400

        normalized_features = normalize_ml_features(ml_features)
        result = analyze_project(normalized_features)

        cursor = connection.execute(
            """
            INSERT INTO project_risk_analyses (
                project_id, analyzed_by, input_features_json, result_json
            )
            VALUES (?, ?, ?, ?)
            """,
            (
                project_id,
                user_id,
                json_value(normalized_features),
                json_value(result),
            ),
        )
        analysis_id = cursor.lastrowid
        connection.commit()

        return jsonify({
            "status": "success",
            "message": "Project risk analysis completed.",
            "analysis_id": analysis_id,
            "result": result,
        }), 200

    finally:
        connection.close()


@profile_bp.route(
    "/projects/<int:project_id>/risk-analyses",
    methods=["GET"]
)
@token_required
def get_project_risk_analyses(project_id):
    connection = get_connection()

    try:
        user_id = g.current_user["id"]

        if not get_project_access(connection, project_id, user_id):
            return jsonify({
                "status": "error",
                "message": "You do not have access to this project."
            }), 403

        rows = connection.execute(
            """
            SELECT id, analyzed_by, input_features_json, result_json,
                   created_at
            FROM project_risk_analyses
            WHERE project_id = ?
            ORDER BY created_at DESC, id DESC
            LIMIT 50
            """,
            (project_id,),
        ).fetchall()

        history = [
            {
                "id": row["id"],
                "analyzed_by": row["analyzed_by"],
                "input_features": to_json(
                    row["input_features_json"],
                    {},
                ),
                "result": to_json(row["result_json"], {}),
                "created_at": row["created_at"],
            }
            for row in rows
        ]

        return jsonify({
            "status": "success",
            "history": history,
        }), 200

    finally:
        connection.close()
