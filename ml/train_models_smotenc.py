
import os
import joblib
import pandas as pd

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import (
    StandardScaler,
    OrdinalEncoder,
    OneHotEncoder
)

from sklearn.tree import DecisionTreeClassifier
from sklearn.ensemble import RandomForestClassifier, ExtraTreesClassifier
from sklearn.linear_model import LogisticRegression

from sklearn.metrics import (
    accuracy_score,
    precision_score,
    recall_score,
    f1_score,
    classification_report,
    confusion_matrix
)

from imblearn.pipeline import Pipeline
from imblearn.over_sampling import SMOTENC


# ==========================================
# PROJECTSHIELD - SMOTENC MODEL TRAINING
# ==========================================

# Load dataset
file_path = "dataset/processed/projectshield_initial_prediction.csv"
df = pd.read_csv(file_path)
# Convert decimal-comma columns into numeric values
decimal_columns = [
    "team_avg_experience_years",
    "planned_duration_months",
    "resource_utilization_pct",
    "requirements_volatility_pct",
    "expected_team_turnover_pct"
]

for col in decimal_columns:
    df[col] = pd.to_numeric(
        df[col].astype(str).str.replace(",", ".", regex=False),
        errors="raise"
    )

print("\nDECIMAL CONVERSION COMPLETED")
print(df[decimal_columns].dtypes)

# Separate features and target
X = df.drop(columns=["target_project_risk_class"])
y = df["target_project_risk_class"]

# Identify numerical and categorical columns
numerical_columns = [
    col for col in X.columns
    if pd.api.types.is_numeric_dtype(X[col])
]

categorical_columns = [
    col for col in X.columns
    if not pd.api.types.is_numeric_dtype(X[col])
]

# Split dataset
X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.20,
    random_state=42,
    stratify=y
)

# Number of numerical and categorical features
n_num = len(numerical_columns)
n_cat = len(categorical_columns)

# First preprocessing stage
preprocessor = ColumnTransformer(
    transformers=[
        ("num", StandardScaler(), numerical_columns),
        (
            "cat",
            OrdinalEncoder(
                handle_unknown="use_encoded_value",
                unknown_value=-1
            ),
            categorical_columns
        )
    ],
    verbose_feature_names_out=False
)

# Categorical feature positions
categorical_indices = list(
    range(n_num, n_num + n_cat)
)

# Second preprocessing stage
postprocessor = ColumnTransformer(
    transformers=[
        ("num", "passthrough", list(range(n_num))),
        (
            "cat",
            OneHotEncoder(handle_unknown="ignore"),
            categorical_indices
        )
    ]
)

# Models
models = {
    "Decision Tree": DecisionTreeClassifier(
        random_state=42
    ),

    "Random Forest": RandomForestClassifier(
        n_estimators=200,
        random_state=42,
        n_jobs=-1
    ),

    "Logistic Regression": LogisticRegression(
        max_iter=2000,
        random_state=42
    ),

    "Extra Trees": ExtraTreesClassifier(
        n_estimators=200,
        random_state=42,
        n_jobs=-1
    )
}

results = []
trained_pipelines = {}

print("PROJECTSHIELD SMOTENC MODEL TRAINING")
print("Numerical features:", n_num)
print("Categorical features:", n_cat)

print("\nOriginal training class distribution:")
print(y_train.value_counts())

# Train and evaluate models
for name, model in models.items():

    pipeline = Pipeline([
        ("preprocessing", preprocessor),

        (
            "smotenc",
            SMOTENC(
                categorical_features=categorical_indices,
                random_state=42,
                k_neighbors=5
            )
        ),

        ("postprocessing", postprocessor),
        ("model", model)
    ])

    print("\n" + "=" * 50)
    print("TRAINING:", name)

    pipeline.fit(X_train, y_train)

    predictions = pipeline.predict(X_test)

    accuracy = accuracy_score(y_test, predictions)

    precision = precision_score(
        y_test,
        predictions,
        average="macro",
        zero_division=0
    )

    recall = recall_score(
        y_test,
        predictions,
        average="macro",
        zero_division=0
    )

    macro_f1 = f1_score(
        y_test,
        predictions,
        average="macro",
        zero_division=0
    )

    high_recall = recall_score(
        y_test,
        predictions,
        labels=["high"],
        average=None,
        zero_division=0
    )[0]

    results.append({
        "Model": name,
        "Accuracy": accuracy,
        "Macro Precision": precision,
        "Macro Recall": recall,
        "Macro F1": macro_f1,
        "High Risk Recall": high_recall
    })

    # Keep the trained pipeline
    trained_pipelines[name] = pipeline

    print("\nClassification Report:")
    print(classification_report(
        y_test,
        predictions,
        zero_division=0
    ))

    print("Confusion Matrix:")
    print(confusion_matrix(
        y_test,
        predictions,
        labels=["low", "medium", "high"]
    ))


# ==========================================
# MODEL COMPARISON
# ==========================================

results_df = pd.DataFrame(results)

results_df = results_df.sort_values(
    by="Macro F1",
    ascending=False
)

print("\n" + "=" * 60)
print("PROJECTSHIELD SMOTENC MODEL COMPARISON")
print("=" * 60)

print(results_df.to_string(index=False))


# ==========================================
# SAVE BEST EXPERIMENTAL MODEL
# ==========================================

best_model_name = results_df.iloc[0]["Model"]

best_pipeline = trained_pipelines[best_model_name]

os.makedirs("models", exist_ok=True)

model_path = "models/projectshield_best_model.joblib"

joblib.dump(best_pipeline, model_path)

# Save model comparison results
results_path = "dataset/processed/smotenc_model_comparison.csv"

results_df.to_csv(results_path, index=False)

print("\nBEST MODEL:", best_model_name)
print("MODEL SAVED:", model_path)
print("COMPARISON SAVED:", results_path)

print("\nSMOTENC MODEL TRAINING COMPLETED!")
