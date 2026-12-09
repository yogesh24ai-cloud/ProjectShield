from flask import Flask, request, jsonify
from backend.profile_routes import profile_bp
from backend.database import init_db
from backend.project_service import analyze_project
from backend.auth_routes import auth_bp
from backend.user_profile_routes import user_profile_bp, ensure_user_profile_schema
from backend.project_routes import project_bp
from backend.evaluation_routes import evaluation_bp
from backend.notification_routes import notification_bp
from backend.completion_routes import completion_bp
from backend.ml_schema import (
    invalid_ml_features,
    missing_ml_features,
    normalize_ml_features,
)


app = Flask(__name__)

# Initialize the database.
init_db()

# Initialize additive personal-profile columns for existing and new accounts.
ensure_user_profile_schema()

# Register application routes.
app.register_blueprint(auth_bp)
app.register_blueprint(user_profile_bp)
app.register_blueprint(profile_bp)
app.register_blueprint(project_bp)
app.register_blueprint(evaluation_bp)
app.register_blueprint(notification_bp)
app.register_blueprint(completion_bp)


@app.route("/health", methods=["GET"])
def health():
    return jsonify({
        "status": "success",
        "message": "ProjectShield API is running!"
    }), 200


@app.route("/predict", methods=["POST"])
def predict():
    try:
        project_data = request.get_json(silent=True)

        if not isinstance(project_data, dict):
            return jsonify({
                "status": "error",
                "message": "Please provide valid JSON project data."
            }), 400

        missing_features = missing_ml_features(project_data)

        if missing_features:
            return jsonify({
                "status": "error",
                "message": "Some required project features are missing.",
                "missing_features": missing_features
            }), 400

        invalid_features = invalid_ml_features(project_data)
        if invalid_features:
            return jsonify({
                "status": "error",
                "message": "Some project features have invalid values.",
                "invalid_features": invalid_features
            }), 400

        result = analyze_project(normalize_ml_features(project_data))

        return jsonify({
            "status": "success",
            "message": "Project risk analysis completed.",
            "result": result
        }), 200

    except Exception as error:
        app.logger.exception("Prediction failed")

        return jsonify({
            "status": "error",
            "message": "Unable to analyze the project."
        }), 500


if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=5001,
        debug=False,
        use_reloader=False
    )