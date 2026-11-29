
import pandas as pd

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import StandardScaler, OneHotEncoder

# Load our initial prediction dataset
file_path = "dataset/processed/projectshield_initial_prediction.csv"

df = pd.read_csv(file_path)

# Separate features and target
X = df.drop(columns=["target_project_risk_class"])
y = df["target_project_risk_class"]

# Identify numerical and categorical columns
numerical_columns = X.select_dtypes(include=["number"]).columns.tolist()
categorical_columns = X.select_dtypes(include=["object"]).columns.tolist()

print("PROJECTSHIELD PREPROCESSING")
print("Total records:", len(df))
print("Total features:", len(X.columns))
print("Numerical features:", len(numerical_columns))
print("Categorical features:", len(categorical_columns))

# Split data: 80% training and 20% testing
X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.20,
    random_state=42,
    stratify=y
)

# Prepare transformations
preprocessor = ColumnTransformer(
    transformers=[
        ("num", StandardScaler(), numerical_columns),
        ("cat", OneHotEncoder(handle_unknown="ignore"), categorical_columns)
    ]
)

# Learn transformations only from training data
X_train_processed = preprocessor.fit_transform(X_train)

# Apply the same transformations to testing data
X_test_processed = preprocessor.transform(X_test)

print("\nTRAINING DATA SHAPE:", X_train_processed.shape)
print("TESTING DATA SHAPE:", X_test_processed.shape)

print("\nTRAINING RISK DISTRIBUTION:")
print(y_train.value_counts())

print("\nTESTING RISK DISTRIBUTION:")
print(y_test.value_counts())

print("\nPREPROCESSING COMPLETED!")
