
import pandas as pd

file_path = "dataset/Project_Failure_Risk/it_project_dataset_risk.csv"

df = pd.read_csv(file_path, sep=';', encoding='utf-8-sig')

target = "target_project_risk_class"

# Features available for initial risk prediction
initial_features = [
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

# Project outcome columns to investigate for monitoring
monitoring_candidates = [
    "schedule_delay_days",
    "actual_duration_days",
    "budget_overrun_pct",
    "actual_budget_uah",
    "deliverable_completion_pct",
    "quality_score_1_5"
]

print("========== PROJECTSHIELD FEATURE AUDIT ==========")

print("\nDATASET SIZE:", df.shape)

print("\nINITIAL PREDICTION FEATURES:")
for column in initial_features:
    print(column)

print("\nTOTAL INITIAL FEATURES:", len(initial_features))

print("\nMONITORING CANDIDATES:")
for column in monitoring_candidates:
    print(column)

print("\nTOTAL MONITORING CANDIDATES:",
      len(monitoring_candidates))

print("\nPREDICTION TARGET:")
print(target)

# Verify that every expected column exists
expected = initial_features + monitoring_candidates + [target]

missing_columns = [col for col in expected if col not in df.columns]

print("\nMISSING EXPECTED COLUMNS:", missing_columns)

print("\nALL ORIGINAL COLUMNS PRESERVED:", len(df.columns) == 30)

print("\nFEATURE AUDIT COMPLETED")
