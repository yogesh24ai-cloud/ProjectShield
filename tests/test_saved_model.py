
import joblib
import pandas as pd

# Load the saved model
model_path = "models/projectshield_best_model.joblib"

print("Loading ProjectShield model...")

model = joblib.load(model_path)

print("MODEL LOADED SUCCESSFULLY!")

# Sample project input
sample_project = {
    "project_type": "Software Development",
    "industry": "IT",
    "methodology": "Agile",
    "complexity": "High",
    "priority": "High",
    "team_size": 5,
    "team_avg_experience_years": 1,
    "planned_budget_uah": 50000,
    "planned_duration_months": 6,
    "planned_effort_hours": 1000,
    "resource_utilization_pct": 90,
    "requirements_volatility_pct": 40,
    "dependency_count": 8,
    "vendor_count": 2,
    "risk_register_count": 3,
    "risk_mitigation_maturity_1_5": 2,
    "stakeholder_engagement_1_5": 2,
    "expected_change_requests": 10,
    "expected_team_turnover_pct": 25,
    "legacy_integration_required": 1,
    "data_quality_maturity_1_5": 2,
    "security_requirements_level_1_5": 4,
    "governance_maturity_1_5": 2
}

# Convert input into DataFrame
input_df = pd.DataFrame([sample_project])

# Generate prediction
prediction = model.predict(input_df)

print("\nPROJECTSHIELD PREDICTION")
print("=" * 40)
print("Predicted Risk Level:", prediction[0])

print("\nMODEL PREDICTION TEST COMPLETED!")
