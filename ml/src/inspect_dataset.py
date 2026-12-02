import sys
import pandas as pd

if len(sys.argv) < 2:
    print("Usage: python src\\inspect_dataset.py <file name in data\\raw>")
    sys.exit(1)

path = "data/raw/" + sys.argv[1]

# CSV or Excel nu auto-aa paarkum
if path.lower().endswith((".xlsx", ".xls")):
    df = pd.read_excel(path)
else:
    df = pd.read_csv(path)

print("=== SHAPE (rows, columns) ===")
print(df.shape)

print("\n=== COLUMN NAMES ===")
print(list(df.columns))

print("\n=== FIRST 5 ROWS ===")
print(df.head().to_string())

print("\n=== MISSING VALUES ===")
print(df.isnull().sum())

print("\n=== DUPLICATE ROWS ===")
print(df.duplicated().sum())

# Label column irundha class count kaatum
for col in df.columns:
    if col.lower() in ("label", "class", "target", "status", "result"):
        print(f"\n=== VALUE COUNTS: {col} ===")
        print(df[col].value_counts())