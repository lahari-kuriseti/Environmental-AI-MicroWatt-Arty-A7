import pandas as pd

# Load cleaned dataset
df = pd.read_csv("Pollution/Dataset/cleaned_air_quality.csv")

# Create CO threshold labels
df["CO_Class"] = (df["CO(GT)"] > 4.0).astype(int)

# Save labelled dataset
df.to_csv(
    "Pollution/Dataset/pollution_training.csv",
    index=False
)

print("Classification labels created!")
print("\nClass distribution:")
print(df["CO_Class"].value_counts())

print("\nLabel meaning:")
print("0 = CO within 1-hour limit (<= 4 mg/m3)")
print("1 = CO above 1-hour limit (> 4 mg/m3)")
