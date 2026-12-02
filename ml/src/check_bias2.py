import pandas as pd
from urllib.parse import urlparse

df = pd.read_csv("data/raw/malicious_phish.csv")
df = df.drop_duplicates()
print("Duplicates remove pannina apram rows:", len(df))

print("\n=== TYPE COUNTS ===")
print(df["type"].value_counts())

# Benign + phishing mattum paarpom
df = df[df["type"].isin(["benign", "phishing"])].copy()


def analyze(u):
    """Oru URL-a oru thadava parse panni (has_scheme, is_https, has_path, has_query, host) tharum.
    Parse fail aana (Invalid IPv6 maadhiri) None tharum."""
    low = u.lower()
    scheme = low.startswith(("http://", "https://"))
    https = low.startswith("https://")
    try:
        p = urlparse(u if scheme else "http://" + u)
        host = (p.hostname or "").lower()
        return scheme, https, p.path not in ("", "/"), bool(p.query), host
    except ValueError:
        return None


results = df["url"].apply(analyze)

# Parse fail aana URLs-a remove pannum
bad = results.isnull()
print("\nParse aagaadha (invalid) URLs:", int(bad.sum()))
df = df[~bad].copy()
results = results[~bad]

df[["has_scheme", "is_https", "has_path", "has_query", "host"]] = pd.DataFrame(
    results.tolist(), index=df.index
)

print("\n=== SCHEME ('http://' or 'https://') irukkura % ===")
print(df.groupby("type")["has_scheme"].mean().round(3))

print("\n=== HTTPS % ===")
print(df.groupby("type")["is_https"].mean().round(3))

print("\n=== PATH irukkura % ===")
print(df.groupby("type")["has_path"].mean().round(3))

print("\n=== QUERY irukkura % ===")
print(df.groupby("type")["has_query"].mean().round(3))

print("\n=== UNIQUE HOSTS per type ===")
print(df.groupby("type")["host"].nunique())

print("\n=== TOP 10 HOSTS in PHISHING ===")
print(df[df["type"] == "phishing"]["host"].value_counts().head(10))

print("\n=== TOP 10 HOSTS in BENIGN ===")
print(df[df["type"] == "benign"]["host"].value_counts().head(10))

print("\n=== Phishing sample 8 ===")
print(df[df["type"] == "phishing"]["url"].sample(8, random_state=1).to_string())

print("\n=== Benign sample 8 ===")
print(df[df["type"] == "benign"]["url"].sample(8, random_state=1).to_string())