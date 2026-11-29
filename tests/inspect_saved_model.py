import joblib

model = joblib.load("models/projectshield_best_model.joblib")

print("MODEL LOADED")

# Inspect the preprocessing pipeline
preprocessor = model.named_steps["preprocessing"]

print("\nPREPROCESSING FEATURES:")
print(preprocessor.get_feature_names_out())

# Inspect the OneHotEncoder
postprocessor = model.named_steps["postprocessing"]

encoder = postprocessor.named_transformers_["cat"]

print("\nONE-HOT ENCODER CATEGORIES:")

for index, categories in enumerate(encoder.categories_):
    print(f"\nFeature {index}:")
    print(categories)
    print("Data types:", [type(value).__name__ for value in categories])

print("\nENCODER INSPECTION COMPLETED")