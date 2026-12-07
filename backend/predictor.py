import joblib
import pandas as pd
from pathlib import Path

MODEL_PATH = (
    Path(__file__).resolve().parent.parent
    / "models"
    / "projectshield_best_model.joblib"
)

# Load the trained model
model = joblib.load(MODEL_PATH)


def predict_project_risk(project_data):

    # Convert input dictionary into a DataFrame
    input_data = pd.DataFrame([project_data])

    # Ensure the model receives the correct feature order
    input_data = input_data[model.feature_names_in_]

    # Predict risk class
    prediction = model.predict(input_data)[0]

    # Get prediction probabilities
    probabilities = model.predict_proba(input_data)[0]

    # Prepare probability results
    probability_results = {
        risk: round(float(probability) * 100, 2)
        for risk, probability in zip(
            model.named_steps["model"].classes_,
            probabilities
        )
    }

    return {
        "predicted_risk": prediction,
        "probabilities": probability_results
    }


if __name__ == "__main__":

    sample_project = {
        "project_type": "software",
        "industry": "finance",
        "methodology": "Agile",
        "complexity": "high",
        "priority": "high",
        "team_size": 5,
        "team_avg_experience_years": 1.5,
        "planned_budget_uah": 50000,
        "planned_duration_months": 6,
        "planned_effort_hours": 1200,
        "resource_utilization_pct": 90,
        "requirements_volatility_pct": 40,
        "dependency_count": 10,
        "vendor_count": 2,
        "risk_register_count": 3,
        "risk_mitigation_maturity_1_5": 2,
        "stakeholder_engagement_1_5": 2,
        "expected_change_requests": 15,
        "expected_team_turnover_pct": 25,
        "legacy_integration_required": 1,
        "data_quality_maturity_1_5": 2,
        "security_requirements_level_1_5": 4,
        "governance_maturity_1_5": 2
    }

    result = predict_project_risk(sample_project)

    print("\nPROJECTSHIELD RISK PREDICTION")
    print("=" * 45)

    print("\nPredicted Risk:", result["predicted_risk"].upper())

    print("\nRisk Probabilities:")

    for risk, probability in result["probabilities"].items():
        print(f"{risk.upper()}: {probability}%")

    print("\nPREDICTION TEST COMPLETED!")