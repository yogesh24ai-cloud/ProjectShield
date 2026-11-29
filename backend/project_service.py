from backend.predictor import predict_project_risk
from backend.risk_explanation import explain_project_risk


def analyze_project(project_data):

    # Predict project risk using ML model
    prediction = predict_project_risk(project_data)

    # Generate risk explanations
    explanations = explain_project_risk(project_data)

    return {
        "predicted_risk": prediction["predicted_risk"],
        "probabilities": prediction["probabilities"],
        "explanations": explanations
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

    result = analyze_project(sample_project)

    print("\nPROJECTSHIELD COMPLETE ANALYSIS")
    print("=" * 45)

    print("\nPredicted Risk:", result["predicted_risk"].upper())

    print("\nRisk Probabilities:")
    for risk, probability in result["probabilities"].items():
        print(f"{risk.upper()}: {probability}%")

    print("\nRISK FACTORS AND RECOMMENDATIONS")

    if result["explanations"]:
        for item in result["explanations"]:
            print("\nRisk Factor:", item["factor"])
            print("Issue:", item["issue"])
            print("Recommendation:", item["recommendation"])
    else:
        print("No major risk factors identified.")

    print("\nPROJECTSHIELD ANALYSIS COMPLETED!")