
import pandas as pd

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import StandardScaler, OneHotEncoder
from sklearn.pipeline import Pipeline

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

from imblearn.pipeline import Pipeline as ImbPipeline
from imblearn.over_sampling import SMOTE

# Load dataset
file_path = "dataset/processed/projectshield_initial_prediction.csv"
df = pd.read_csv(file_path)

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

# Preprocessing
preprocessor = ColumnTransformer(
    transformers=[
        ("num", StandardScaler(), numerical_columns),
        ("cat", OneHotEncoder(handle_unknown="ignore"), categorical_columns)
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

print("PROJECTSHIELD SMOTE MODEL TRAINING")
print("\nOriginal training class distribution:")
print(y_train.value_counts())

# Train and evaluate models
for name, model in models.items():

    pipeline = ImbPipeline([
        ("preprocessing", preprocessor),
        ("smote", SMOTE(random_state=42)),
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

# Compare models
results_df = pd.DataFrame(results)

print("\n" + "=" * 60)
print("PROJECTSHIELD SMOTE MODEL COMPARISON")
print("=" * 60)

print(
    results_df.sort_values(
        by="Macro F1",
        ascending=False
    ).to_string(index=False)
)

print("\nSMOTE MODEL TRAINING COMPLETED!")
