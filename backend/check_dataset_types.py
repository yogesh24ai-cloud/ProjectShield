import pandas as pd

file_path = "dataset/processed/projectshield_initial_prediction.csv"

df = pd.read_csv(file_path)

check_columns = [
    "team_avg_experience_years",
    "planned_duration_months",
    "resource_utilization_pct",
    "requirements_volatility_pct",
    "expected_team_turnover_pct"
]

print("\nPROJECTSHIELD DATA TYPE CHECK")
print("=" * 50)

for col in check_columns:
    print(f"\nColumn: {col}")
    print("Data type:", df[col].dtype)
    print("Sample values:", df[col].head(10).tolist())

print("\nDATA TYPE CHECK COMPLETED!")