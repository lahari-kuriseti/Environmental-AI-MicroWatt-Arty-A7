import joblib
from sklearn.tree import export_text

# Load trained model
model = joblib.load(
    "Pollution/Python/pollution_model.pkl"
)

features = [
    "C6H6(GT)",
    "NOx(GT)",
    "NO2(GT)",
    "PT08.S1(CO)",
    "PT08.S5(O3)"
]

# Extract decision rules
rules = export_text(
    model,
    feature_names=features,
    decimals=4
)

print("POLLUTION DECISION TREE RULES")
print("=============================")
print(rules)

# Save rules to a text file
with open(
    "Pollution/Python/pollution_tree_rules.txt",
    "w"
) as file:
    file.write(rules)

print("\nDecision rules exported successfully!")
