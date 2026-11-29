
import pandas as pd
import numpy as np

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import (
    StandardScaler,
    OrdinalEncoder,
    OneHotEncoder
)

from sklearn.ensemble import ExtraTreesClassifier
from sklearn.linear_model import LogisticRegression

from sklearn.metrics import (
    precision_score,
    recall_score,
    f1_score
)

from imblearn.pipeline import Pipeline
from imblearn.over_sampling import SMOTENC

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

n_num = len(numerical_columns)
n_cat = len(categorical_columns)

categorical_indices = list(range(n_num, n_num + n_cat))

# Split into training, validation and test sets
X_temp, X_test, y_temp, y_test = train_test_split(
    X, y,
    test_size=0.20,
    random_state=42,
    stratify=y
)

X_train, X_val, y_train, y_val = train_test_split(
    X_temp, y_temp,
    test_size=0.25,
    random_state=42,
    stratify=y_temp
)

print("PROJECTSHIELD HIGH-RISK THRESHOLD ANALYSIS")
print("Training records:", len(X_train))
print("Validation records:", len(X_val))
print("Reserved test records:", len(X_test))

# Preprocessing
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
    "Extra Trees": ExtraTreesClassifier(
        n_estimators=200,
        random_state=42,
        n_jobs=-1
    ),

    "Logistic Regression": LogisticRegression(
        max_iter=2000,
        random_state=42
    )
}

# Thresholds to investigate
thresholds = np.arange(0.05, 0.96, 0.05)

all_results = []

for name, model in models.items():

    print("\n" + "=" * 65)
    print("MODEL:", name)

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

    # Train using training data only
    pipeline.fit(X_train, y_train)

    # Get validation probabilities
    probabilities = pipeline.predict_proba(X_val)

    classes = list(pipeline.named_steps["model"].classes_)
    high_index = classes.index("high")

    non_high_indices = [
        i for i, label in enumerate(classes)
        if label != "high"
    ]

    model_results = []

    for threshold in thresholds:

        predictions = []

        for row in probabilities:

            if row[high_index] >= threshold:
                predictions.append("high")
            else:
                best_index = max(
                    non_high_indices,
                    key=lambda i: row[i]
                )
                predictions.append(classes[best_index])

        # High-risk metrics
        high_precision = precision_score(
            y_val,
            predictions,
            labels=["high"],
            average=None,
            zero_division=0
        )[0]

        high_recall = recall_score(
            y_val,
            predictions,
            labels=["high"],
            average=None,
            zero_division=0
        )[0]

        macro_f1 = f1_score(
            y_val,
            predictions,
            average="macro",
            zero_division=0
        )

        # Count actual high-risk projects detected
        true_positives = sum(
            (actual == "high" and predicted == "high")
            for actual, predicted in zip(y_val, predictions)
        )

        # Count non-high-risk projects incorrectly flagged high
        false_positives = sum(
            (actual != "high" and predicted == "high")
            for actual, predicted in zip(y_val, predictions)
        )

        model_results.append({
            "Model": name,
            "Threshold": round(threshold, 2),
            "High Precision": round(high_precision, 4),
            "High Recall": round(high_recall, 4),
            "Detected High": true_positives,
            "False Alarms": false_positives,
            "Macro F1": round(macro_f1, 4)
        })

    results_df = pd.DataFrame(model_results)

    print("\nTHRESHOLD PERFORMANCE:")
    print(results_df.to_string(index=False))

    all_results.extend(model_results)

# Combined results
final_df = pd.DataFrame(all_results)

print("\n" + "=" * 75)
print("PROJECTSHIELD HIGH-RISK THRESHOLD COMPARISON")
print("=" * 75)

print(final_df.to_string(index=False))

print("\nHIGH-RISK THRESHOLD ANALYSIS COMPLETED!")
print("The test dataset was not used for threshold selection.")
