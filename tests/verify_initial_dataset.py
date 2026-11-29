
import pandas as pd
from pathlib import Path

# Load the prepared dataset
file_path = Path(
    "dataset/processed/projectshield_initial_prediction.csv"
)

df = pd.read_csv(file_path)

target = "target_project_risk_class"

print("PROJECTSHIELD DATASET VERIFICATION")
print("-----------------------------------")

print("Records:", len(df))
print("Total columns:", len(df.columns))
print("Missing values:", df.isnull().sum().sum())
print("Duplicate rows:", df.duplicated().sum())

print("\nRisk Class Distribution:")
print(df[target].value_counts())

print("\nRisk Class Percentages:")
print(df[target].value_counts(normalize=True).mul(100).round(2))

print("\nTarget column exists:", target in df.columns)
print("Verification completed!")
