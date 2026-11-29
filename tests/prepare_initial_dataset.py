
import pandas as pd
from pathlib import Path

# Original dataset
input_path = Path(
    "dataset/Project_Failure_Risk/it_project_dataset_risk.csv"
)

# Load dataset
df = pd.read_csv(input_path, sep=";")

# Features available at project initiation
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

# Prediction target
target = "target_project_risk_class"

# Select prediction columns
selected_columns = initial_features + [target]
initial_df = df[selected_columns].copy()

# Create output directory
output_dir = Path("dataset/processed")
output_dir.mkdir(parents=True, exist_ok=True)

# Save separate dataset
output_path = output_dir / "projectshield_initial_prediction.csv"
initial_df.to_csv(output_path, index=False)

print("INITIAL DATASET CREATED SUCCESSFULLY!")
print("Records:", len(initial_df))
print("Features:", len(initial_features))
print("Total columns:", len(initial_df.columns))
print("Missing values:", initial_df.isnull().sum().sum())
print("\nRisk class distribution:")
print(initial_df[target].value_counts())
print("\nSaved to:", output_path)
