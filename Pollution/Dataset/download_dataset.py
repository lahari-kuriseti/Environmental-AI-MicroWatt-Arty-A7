from ucimlrepo import fetch_ucirepo

# Download the UCI Air Quality dataset
air_quality = fetch_ucirepo(id=360)

# Combine features and targets
data = air_quality.data.features

# Save dataset
data.to_csv("Pollution/Dataset/air_quality.csv", index=False)

print("Dataset downloaded successfully!")
print("Shape:", data.shape)
print(data.head())
