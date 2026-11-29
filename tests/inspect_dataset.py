
import pandas as pd

file_path = "dataset/Project_Failure_Risk/it_project_dataset_risk.csv"

# Read semicolon-separated dataset
df = pd.read_csv(
    file_path,
    sep=";",
    decimal=",",
    encoding="utf-8-sig"
)
print("\nMISSING VALUES:")
print(df.isnull().sum().to_string())

print("\nTOTAL MISSING VALUES:")
print(df.isnull().sum().sum())

print("\nDUPLICATE ROWS:")
print(df.duplicated().sum())

print("\nDATA TYPES:")
print(df.dtypes.to_string())

print("\nRISK CLASS DISTRIBUTION:")
print(df["target_project_risk_class"].value_counts(dropna=False).to_string())

print("Dataset loaded successfully!")
print("\nShape:", df.shape)

print("\nColumn names:")
print(df.columns.tolist())

print("\nFirst 5 rows:")
print(df.head())

print("\nMissing values:")
print(df.isnull().sum())
print("\n========== DATASET QUALITY REPORT ==========")

print("Total records:", len(df))
print("Total columns:", len(df.columns))

print("\nTotal missing values:")
print(df.isnull().sum().sum())

print("\nDuplicate records:")
print(df.duplicated().sum())

print("\nRisk class distribution:")
print(df["target_project_risk_class"].value_counts(dropna=False))

print("\nRisk class percentages:")
print(
    df["target_project_risk_class"]
    .value_counts(normalize=True, dropna=False)
    .mul(100)
    .round(2)
)
