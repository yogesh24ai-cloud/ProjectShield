"""Personal account profile API.

This profile is separate from each project's profile and risk questionnaire.
The preferred project role is informational only; actual project membership
roles remain controlled by project_members.
"""
import json
import sqlite3

from flask import Blueprint, g, jsonify, request

from backend.auth_routes import token_required
from backend.database import get_connection


user_profile_bp = Blueprint("user_profile", __name__)


def ensure_user_profile_schema():
    """Add profile fields safely to existing users without data loss."""
    connection = get_connection()
    try:
        existing = {
            row["name"]
            for row in connection.execute("PRAGMA table_info(users)").fetchall()
        }
        additions = {
            "course": "TEXT",
            "study_year": "TEXT",
            "college": "TEXT",
            "has_project_experience": "INTEGER",
            "skills_json": "TEXT NOT NULL DEFAULT '[]'",
            "preferred_project_role": "TEXT",
            "profile_completed": "INTEGER NOT NULL DEFAULT 0",
            "profile_updated_at": "TEXT",
        }
        for column, definition in additions.items():
            if column not in existing:
                connection.execute(
                    f"ALTER TABLE users ADD COLUMN {column} {definition}"
                )
        connection.execute(
            """
            INSERT OR IGNORE INTO schema_migrations (version, description)
            VALUES (5, 'Personal user profile fields')
            """
        )
        connection.commit()
    finally:
        connection.close()


def _profile_from_row(row):
    try:
        skills = json.loads(row["skills_json"] or "[]")
        if not isinstance(skills, list):
            skills = []
    except (TypeError, ValueError):
        skills = []

    return {
        "id": row["id"],
        "full_name": row["full_name"],
        "email": row["email"],
        "course": row["course"],
        "study_year": row["study_year"],
        "college": row["college"],
        "has_project_experience": (
            None if row["has_project_experience"] is None
            else bool(row["has_project_experience"])
        ),
        "skills": skills,
        "preferred_project_role": row["preferred_project_role"],
        "profile_completed": bool(row["profile_completed"]),
    }


@user_profile_bp.route("/auth/profile", methods=["GET"])
@token_required
def get_user_profile():
    ensure_user_profile_schema()
    connection = get_connection()
    try:
        row = connection.execute(
            """
            SELECT id, full_name, email, course, study_year, college,
                   has_project_experience, skills_json,
                   preferred_project_role, profile_completed
            FROM users WHERE id = ?
            """,
            (g.current_user["id"],),
        ).fetchone()
        if row is None:
            return jsonify({"status": "error", "message": "User not found."}), 404
        return jsonify({"status": "success", "profile": _profile_from_row(row)}), 200
    finally:
        connection.close()


@user_profile_bp.route("/auth/profile", methods=["PUT"])
@token_required
def save_user_profile():
    ensure_user_profile_schema()
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify({"status": "error", "message": "Please provide valid JSON data."}), 400

    course = data.get("course")
    study_year = data.get("study_year")
    college = data.get("college")
    experience = data.get("has_project_experience")
    skills = data.get("skills")
    role = data.get("preferred_project_role")

    allowed_courses = {
        "CSE", "CSE (AI&ML)", "ISE", "ECE", "EEE", "Mechanical",
        "Civil", "Other",
    }
    allowed_years = {"1st year", "2nd year", "3rd year", "4th year", "Other"}
    allowed_roles = {"Leader", "Team member"}
    allowed_skills = {
        "Python", "C", "C++", "Java", "Dart", "Flutter", "HTML/CSS",
        "JavaScript", "SQL", "Machine Learning", "UI/UX", "Research",
        "Communication", "Project Management", "Other",
    }

    if not isinstance(course, str) or course not in allowed_courses:
        return jsonify({"status": "error", "message": "Please select a valid course."}), 400
    if not isinstance(study_year, str) or study_year not in allowed_years:
        return jsonify({"status": "error", "message": "Please select a valid study year."}), 400
    if not isinstance(college, str) or not college.strip() or len(college.strip()) > 160:
        return jsonify({"status": "error", "message": "Please enter your college name (up to 160 characters)."}), 400
    if not isinstance(experience, bool):
        return jsonify({"status": "error", "message": "Please tell us whether you have worked on projects before."}), 400
    if not isinstance(skills, list) or len(skills) > len(allowed_skills):
        return jsonify({"status": "error", "message": "Please select valid skills."}), 400
    if any(not isinstance(skill, str) or skill not in allowed_skills for skill in skills):
        return jsonify({"status": "error", "message": "One or more selected skills are invalid."}), 400
    if len(skills) != len(set(skills)):
        return jsonify({"status": "error", "message": "Please do not select the same skill more than once."}), 400
    if not isinstance(role, str) or role not in allowed_roles:
        return jsonify({"status": "error", "message": "Please select your preferred project role."}), 400

    connection = get_connection()
    try:
        connection.execute(
            """
            UPDATE users
            SET course = ?, study_year = ?, college = ?,
                has_project_experience = ?, skills_json = ?,
                preferred_project_role = ?, profile_completed = 1,
                profile_updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """,
            (
                course, study_year, college.strip(), int(experience),
                json.dumps(skills, ensure_ascii=False), role,
                g.current_user["id"],
            ),
        )
        connection.commit()
        row = connection.execute(
            """
            SELECT id, full_name, email, course, study_year, college,
                   has_project_experience, skills_json,
                   preferred_project_role, profile_completed
            FROM users WHERE id = ?
            """,
            (g.current_user["id"],),
        ).fetchone()
        return jsonify({
            "status": "success",
            "message": "Personal profile saved successfully.",
            "profile": _profile_from_row(row),
        }), 200
    except sqlite3.Error:
        connection.rollback()
        raise
    finally:
        connection.close()
