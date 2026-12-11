import numpy as np
import pandas as pd
import joblib

from sklearn.model_selection import train_test_split

# Load the trained model and pollution dataset
model = joblib.load("Pollution/Python/pollution_model.pkl")
df = pd.read_csv("Pollution/Dataset/pollution_training.csv")

# Use exactly the same features and order as model training
features = [
    "C6H6(GT)",
    "NOx(GT)",
    "NO2(GT)",
    "PT08.S1(CO)",
    "PT08.S5(O3)"
]

X = df[features]
y = df["CO_Class"]

# Recreate the original test dataset
X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.20,
    random_state=42,
    stratify=y
)

# Original Python predictions
original_predictions = model.predict(X_test)

# Convert measurements to FPGA integer format (value x 100)
X_integer = np.floor(X_test.to_numpy() * 100).astype(np.uint32)

# Convert back to decimal values for quantized Python predictions
X_quantized = X_integer.astype(float) / 100.0
quantized_predictions = model.predict(X_quantized)

# Check whether quantization changes any predictions
differences = np.sum(original_predictions != quantized_predictions)

# Export test vectors for VHDL simulation
output_file = "Pollution/Testbench/pollution_test_vectors.txt"

with open(output_file, "w") as file:
    for values, prediction in zip(X_integer, quantized_predictions):
        row = [int(value) for value in values]
        row.append(int(prediction))
        file.write(" ".join(map(str, row)) + "\n")

print("POLLUTION FPGA VERIFICATION DATA")
print("--------------------------------")
print("Test records:", len(X_test))
print("Quantization prediction differences:", differences)
print("Test vectors saved to:", output_file)
print("Feature order:", features)
print("Each row contains 5 inputs followed by expected class.")
