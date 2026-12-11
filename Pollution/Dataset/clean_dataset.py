import pandas as pd

# Load original dataset
df = pd.read_csv("Pollution/Dataset/air_quality.csv")

# Replace invalid sensor readings
df = df.replace(-200, pd.NA)

# Convert measurement columns into numeric values
measurement_columns = [
    "CO(GT)",
    "PT08.S1(CO)",
    "C6H6(GT)",
    "PT08.S2(NMHC)",
    "NOx(GT)",
    "PT08.S3(NOx)",
    "NO2(GT)",
    "PT08.S4(NO2)",
    "PT08.S5(O3)",
    "T",
    "RH",
    "AH"
]

for column in measurement_columns:
    df[column] = pd.to_numeric(
        df[column].astype(str).str.replace(",", ".", regex=False),
        errors="coerce"
    )

# Select the six initial input features
features = [
    "CO(GT)",
    "C6H6(GT)",
    "NOx(GT)",
    "NO2(GT)",
    "PT08.S1(CO)",
    "PT08.S5(O3)"
]

# Keep only rows with all six valid measurements
clean_df = df[features].dropna().copy()

# Save cleaned dataset
clean_df.to_csv(
    "Pollution/Dataset/cleaned_air_quality.csv",
    index=False
)

print("Dataset cleaning completed!")
print("Original records:", len(df))
print("Clean records:", len(clean_df))
print("\nCleaned dataset:")
print(clean_df.head())
print("\nMissing values:")
print(clean_df.isna().sum())
