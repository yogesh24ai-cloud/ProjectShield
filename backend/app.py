
from flask import Flask, request, jsonify
from backend.project_service import analyze_project

app = Flask(__name__)

# All 23 features required by the ML model
REQUIRED_FEATURES = [
    "project_type",
    "industry",
    "methodology",
    "complexity",
    "priority",
    "team_size",
    "team_avg_experience_years",
    "planned_budget_uah",
    "planned_duration_months",
    "planned_effort_hours",
    "resource_utilization_pct",
    "requirements_volatility_pct",
    "dependency_count",
    "vendor_count",
    "risk_register_count",
    "risk_mitigation_maturity_1_5",
    "stakeholder_engagement_1_5",
    "expected_change_requests",
    "expected_team_turnover_pct",
    "legacy_integration_required",
    "data_quality_maturity_1_5",
    "security_requirements_level_1_5",
    "governance_maturity_1_5"
]


@app.route("/health", methods=["GET"])
def health():
    return jsonify({
        "status": "success",
        "message": "ProjectShield API is running!"
    })


@app.route("/predict", methods=["POST"])
def predict():
    try:
        project_data = request.get_json(silent=True)

        if not isinstance(project_data, dict):
            return jsonify({
                "status": "error",
                "message": "Please provide valid JSON project data."
            }), 400

        missing_features = [
            feature for feature in REQUIRED_FEATURES
            if feature not in project_data
        ]

        if missing_features:
            return jsonify({
                "status": "error",
                "message": "Some required project features are missing.",
                "missing_features": missing_features
            }), 400

        result = analyze_project(project_data)

        return jsonify({
            "status": "success",
            "message": "Project risk analysis completed.",
            "result": result
        }), 200

    except Exception as error:
        app.logger.exception("Prediction failed")

        return jsonify({
            "status": "error",
            "message": "Unable to analyze the project.",
            "details": str(error)
        }), 500


if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=5000,
        debug=False,
        use_reloader=False
    )
