import joblib

model = joblib.load("models/projectshield_best_model.joblib")

print("\nPROJECTSHIELD PREPROCESSING INSPECTION")
print("=" * 50)

preprocessor = model.named_steps["preprocessing"]

print("\nTransformer details:")

for name, transformer, columns in preprocessor.transformers_:
    print("\nTransformer:", name)
    print("Columns:", columns)
    print("Transformer type:", type(transformer))

    if hasattr(transformer, "categories_"):
        print("Learned categories:")
        for categories in transformer.categories_:
            print(categories[:10])

    if hasattr(transformer, "steps"):
        print("Pipeline steps:")
        for step_name, step in transformer.steps:
            print(step_name, type(step))

print("\nPREPROCESSING INSPECTION COMPLETED!")