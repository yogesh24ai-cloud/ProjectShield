
import json
import urllib.request
import urllib.error

# Sample project data containing all 23 required features
project_data = {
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

url = "http://127.0.0.1:5000/predict"

request_data = json.dumps(project_data).encode("utf-8")

req = urllib.request.Request(
    url,
    data=request_data,
    headers={"Content-Type": "application/json"},
    method="POST"
)

try:
    with urllib.request.urlopen(req) as response:
        result = json.loads(response.read().decode("utf-8"))

        print("\nPROJECTSHIELD API TEST")
        print("======================")
        print(json.dumps(result, indent=4))

except urllib.error.HTTPError as error:
    print("HTTP Error:", error.code)
    print(error.read().decode("utf-8"))

except Exception as error:
    print("Connection Error:", error)
