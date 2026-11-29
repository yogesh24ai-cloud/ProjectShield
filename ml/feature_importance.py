
import pandas as pd

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import StandardScaler, OneHotEncoder
from sklearn.pipeline import Pipeline
from sklearn.ensemble import ExtraTreesClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.inspection import permutation_importance

# Load dataset
file_path = "dataset/processed/projectshield_initial_prediction.csv"
df = pd.read_csv(file_path)

X = df.drop(columns=["target_project_risk_class"])
y = df["target_project_risk_class"]

# Identify numerical and categorical features
numerical_columns = [
    col for col in X.columns
    if pd.api.types.is_numeric_dtype(X[col])
]

categorical_columns = [
    col for col in X.columns
    if not pd.api.types.is_numeric_dtype(X[col])
]

# Keep test data separate
X_temp, X_test, y_temp, y_test = train_test_split(
    X,
    y,
    test_size=0.20,
    random_state=42,
    stratify=y
)

# Split remaining data into training and validation
X_train, X_val, y_train, y_val = train_test_split(
    X_temp,
    y_temp,
    test_size=0.25,
    random_state=42,
    stratify=y_temp
)

print("PROJECTSHIELD FEATURE IMPORTANCE ANALYSIS")
print("Training records:", len(X_train))
print("Validation records:", len(X_val))
print("Reserved test records:", len(X_test))

# Preprocessing
preprocessor = ColumnTransformer(
    transformers=[
        ("num", StandardScaler(), numerical_columns),
        ("cat", OneHotEncoder(handle_unknown="ignore"), categorical_columns)
    ]
)

# Models
models = {
    "Extra Trees": ExtraTreesClassifier(
        n_estimators=200,
        class_weight="balanced",
        random_state=42,
        n_jobs=-1
    ),

    "Logistic Regression": LogisticRegression(
        class_weight="balanced",
        max_iter=2000,
        random_state=42
    )
}

all_results = []

for name, model in models.items():

    print("\n" + "=" * 60)
    print("MODEL:", name)

    pipeline = Pipeline([
        ("preprocessing", preprocessor),
        ("model", model)
    ])

    # Train model
    pipeline.fit(X_train, y_train)

    # Calculate permutation importance
    importance = permutation_importance(
        pipeline,
        X_val,
        y_val,
        scoring="f1_macro",
        n_repeats=5,
        random_state=42,
        n_jobs=-1
    )

    # Create results table
    importance_df = pd.DataFrame({
        "Feature": X.columns,
        "Importance": importance.importances_mean,
        "Standard Deviation": importance.importances_std
    })

    importance_df = importance_df.sort_values(
        by="Importance",
        ascending=False
    )

    print("\nTOP 15 IMPORTANT FEATURES:")
    print(importance_df.head(15).to_string(index=False))

    # Save individual model results
    safe_name = name.lower().replace(" ", "_")

    importance_df.to_csv(
        f"dataset/processed/{safe_name}_feature_importance.csv",
        index=False
    )

    for _, row in importance_df.iterrows():
        all_results.append({
            "Model": name,
            "Feature": row["Feature"],
            "Importance": row["Importance"],
            "Standard Deviation": row["Standard Deviation"]
        })

# Save combined results
combined_df = pd.DataFrame(all_results)

combined_df.to_csv(
    "dataset/processed/combined_feature_importance.csv",
    index=False
)

print("\nFEATURE IMPORTANCE ANALYSIS COMPLETED!")
print("Results saved in dataset/processed/")
print("Reserved test data was not used.")
