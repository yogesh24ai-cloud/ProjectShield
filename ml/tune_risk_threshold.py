
import pandas as pd
import numpy as np

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import StandardScaler, OrdinalEncoder, OneHotEncoder
from sklearn.ensemble import ExtraTreesClassifier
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

# Load dataset
file_path = "dataset/processed/projectshield_initial_prediction.csv"
df = pd.read_csv(file_path)

X = df.drop(columns=["target_project_risk_class"])
y = df["target_project_risk_class"]

# Identify feature types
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

print("PROJECTSHIELD THRESHOLD TUNING")
print("Training records:", len(X_train))
print("Validation records:", len(X_val))
print("Testing records:", len(X_test))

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

thresholds = np.arange(0.05, 0.96, 0.05)

all_results = []

# Train, tune and evaluate
for name, model in models.items():

    print("\n" + "=" * 55)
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

    # Fit only on training data
    pipeline.fit(X_train, y_train)

    # Get validation probabilities
    val_probabilities = pipeline.predict_proba(X_val)

    classes = list(pipeline.named_steps["model"].classes_)
    high_index = classes.index("high")

    high_probabilities = val_probabilities[:, high_index]

    best_threshold = None
    best_macro_f1 = -1
    best_val_predictions = None

    # Find the threshold with the best validation macro F1
    for threshold in thresholds:

        predictions = []

        for probabilities in val_probabilities:

            if probabilities[high_index] >= threshold:
                predictions.append("high")
            else:
                non_high_classes = [
                    i for i, label in enumerate(classes)
                    if label != "high"
                ]

                best_non_high = max(
                    non_high_classes,
                    key=lambda i: probabilities[i]
                )

                predictions.append(classes[best_non_high])

        score = f1_score(
            y_val,
            predictions,
            labels=["low", "medium", "high"],
            average="macro",
            zero_division=0
        )

        if score > best_macro_f1:
            best_macro_f1 = score
            best_threshold = threshold
            best_val_predictions = predictions

    print("\nBest validation threshold:", round(best_threshold, 2))
    print("Validation Macro F1:", round(best_macro_f1, 4))

    print("\nValidation Classification Report:")
    print(classification_report(
        y_val,
        best_val_predictions,
        zero_division=0
    ))

    # Evaluate selected threshold on untouched test data
    test_probabilities = pipeline.predict_proba(X_test)

    test_predictions = []

    for probabilities in test_probabilities:

        if probabilities[high_index] >= best_threshold:
            test_predictions.append("high")
        else:
            non_high_classes = [
                i for i, label in enumerate(classes)
                if label != "high"
            ]

            best_non_high = max(
                non_high_classes,
                key=lambda i: probabilities[i]
            )

            test_predictions.append(classes[best_non_high])

    accuracy = accuracy_score(y_test, test_predictions)

    macro_precision = precision_score(
        y_test,
        test_predictions,
        average="macro",
        zero_division=0
    )

    macro_recall = recall_score(
        y_test,
        test_predictions,
        average="macro",
        zero_division=0
    )

    macro_f1 = f1_score(
        y_test,
        test_predictions,
        average="macro",
        zero_division=0
    )

    high_recall = recall_score(
        y_test,
        test_predictions,
        labels=["high"],
        average=None,
        zero_division=0
    )[0]

    print("\nTEST SET RESULTS")
    print("Selected threshold:", round(best_threshold, 2))
    print("Accuracy:", round(accuracy, 4))
    print("Macro Precision:", round(macro_precision, 4))
    print("Macro Recall:", round(macro_recall, 4))
    print("Macro F1:", round(macro_f1, 4))
    print("High Risk Recall:", round(high_recall, 4))

    print("\nTest Classification Report:")
    print(classification_report(
        y_test,
        test_predictions,
        zero_division=0
    ))

    print("Test Confusion Matrix:")
    print(confusion_matrix(
        y_test,
        test_predictions,
        labels=["low", "medium", "high"]
    ))

    all_results.append({
        "Model": name,
        "Threshold": best_threshold,
        "Accuracy": accuracy,
        "Macro Precision": macro_precision,
        "Macro Recall": macro_recall,
        "Macro F1": macro_f1,
        "High Risk Recall": high_recall
    })

# Final comparison
results_df = pd.DataFrame(all_results)

print("\n" + "=" * 65)
print("PROJECTSHIELD THRESHOLD TUNING COMPARISON")
print("=" * 65)

print(results_df.to_string(index=False))

print("\nTHRESHOLD TUNING COMPLETED!")
