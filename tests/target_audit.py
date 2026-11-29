
import pandas as pd
from pathlib import Path

file_path = Path(
    "dataset/Project_Failure_Risk/it_project_dataset_risk.csv"
)

df = pd.read_csv(file_path, sep=";")

outcome_columns = [
    "schedule_delay_days",
    "actual_duration_days",
    "budget_overrun_pct",
    "actual_budget_uah",
    "deliverable_completion_pct",
    "quality_score_1_5"
]

# Convert comma decimals into numeric values
decimal_columns = [
    "budget_overrun_pct",
    "deliverable_completion_pct",
    "quality_score_1_5"
]

for column in decimal_columns:
    df[column] = pd.to_numeric(
        df[column].astype(str).str.replace(",", ".", regex=False),
        errors="raise"
    )

print("TARGET CLASS OUTCOME AUDIT")
print("\nAverage outcome values by risk class:\n")

summary = df.groupby("target_project_risk_class")[outcome_columns].mean().round(2)

print(summary.to_string())

print("\nTARGET AUDIT COMPLETED!")
