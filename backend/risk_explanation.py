
# ==========================================
# PROJECTSHIELD - RISK EXPLANATION ENGINE
# ==========================================

def explain_project_risk(project_data):

    explanations = []

    # 1. Project complexity
    complexity = str(project_data.get("complexity", "")).lower()

    if complexity in ["high", "very high"]:
        explanations.append({
            "factor": "Project Complexity",
            "issue": "The project has high complexity.",
            "recommendation": "Break the project into smaller tasks and review technical requirements carefully."
        })

    # 2. Resource utilization
    utilization = project_data.get("resource_utilization_pct", 0)

    if utilization >= 85:
        explanations.append({
            "factor": "Resource Utilization",
            "issue": "Resources are heavily utilized.",
            "recommendation": "Redistribute workloads and provide additional resources where possible."
        })

    # 3. Team experience
    experience = project_data.get("team_avg_experience_years", 0)

    if experience < 2:
        explanations.append({
            "factor": "Team Experience",
            "issue": "The team has limited average experience.",
            "recommendation": "Provide mentoring, training, and regular technical reviews."
        })

    # 4. Requirements volatility
    volatility = project_data.get("requirements_volatility_pct", 0)

    if volatility >= 30:
        explanations.append({
            "factor": "Requirements Volatility",
            "issue": "Project requirements may change frequently.",
            "recommendation": "Conduct regular requirement reviews and obtain stakeholder approval for changes."
        })

    # 5. Risk mitigation maturity
    mitigation = project_data.get("risk_mitigation_maturity_1_5", 5)

    if mitigation <= 2:
        explanations.append({
            "factor": "Risk Mitigation",
            "issue": "Risk mitigation practices need improvement.",
            "recommendation": "Create a risk register and assign mitigation actions to team members."
        })

    # 6. Stakeholder engagement
    engagement = project_data.get("stakeholder_engagement_1_5", 5)

    if engagement <= 2:
        explanations.append({
            "factor": "Stakeholder Engagement",
            "issue": "Stakeholder engagement is low.",
            "recommendation": "Schedule regular meetings and collect stakeholder feedback."
        })

    # 7. Expected team turnover
    turnover = project_data.get("expected_team_turnover_pct", 0)

    if turnover >= 20:
        explanations.append({
            "factor": "Team Turnover",
            "issue": "Expected team turnover is high.",
            "recommendation": "Document project knowledge and establish backup responsibilities."
        })

    # 8. Security requirements
    security = project_data.get("security_requirements_level_1_5", 1)

    if security >= 4:
        explanations.append({
            "factor": "Security Requirements",
            "issue": "The project has demanding security requirements.",
            "recommendation": "Include security reviews, access controls, and testing throughout development."
        })

    return explanations


# ==========================================
# TEST THE RISK EXPLANATION ENGINE
# ==========================================

if __name__ == "__main__":

    sample_project = {
    "complexity": "Low",
    "resource_utilization_pct": 50,
    "team_avg_experience_years": 5,
    "requirements_volatility_pct": 10,
    "risk_mitigation_maturity_1_5": 5,
    "stakeholder_engagement_1_5": 5,
    "expected_team_turnover_pct": 5,
    "security_requirements_level_1_5": 2
}

    results = explain_project_risk(sample_project)

    print("\nPROJECTSHIELD RISK EXPLANATION")
    print("=" * 45)

    if results:
        for item in results:
            print("\nRisk Factor:", item["factor"])
            print("Issue:", item["issue"])
            print("Recommendation:", item["recommendation"])
    else:
        print("No major risk factors identified.")

    print("\nRISK EXPLANATION TEST COMPLETED!")
