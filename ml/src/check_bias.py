import pandas as pd
from urllib.parse import urlparse

# Excel romba slow, so oru thadava CSV-a convert pannidalaam
merged = pd.read_excel("data/raw/merged_features_final.xlsx")
dns = pd.read_excel("data/raw/dns_feature_94k.xlsx")
merged.to_csv("data/raw/merged_features_final.csv", index=False)
dns.to_csv("data/raw/dns_feature_94k.csv", index=False)
print("CSV files saved.\n")


def host(u):
    return (urlparse(u).hostname or "").lower()


def has_path(u):
    return urlparse(u).path not in ("", "/")


for name, df in [("MERGED (60k)", merged), ("DNS (94k)", dns)]:
    print("=" * 50)
    print(name)
    df = df.copy()
    df["has_path"] = df["url"].apply(has_path)
    df["has_query"] = df["url"].apply(lambda u: bool(urlparse(u).query))
    df["host"] = df["url"].apply(host)

    print("\nURL-la path irukkra percentage (label-wise):")
    print(df.groupby("label")["has_path"].mean().round(3))

    print("\nURL-la query (?...) irukkra percentage:")
    print(df.groupby("label")["has_query"].mean().round(3))

    print("\nUnique hosts per label:")
    print(df.groupby("label")["host"].nunique())

    print("\nTop 10 hosts in PHISHING URLs:")
    print(df[df["label"] == "phishing"]["host"].value_counts().head(10))

    print("\ndomain_age == -1 percentage (label-wise):")
    print((df["domain_age"] == -1).groupby(df["label"]).mean().round(3))

    print("\ndomain_age missing percentage (label-wise):")
    print(df["domain_age"].isnull().groupby(df["label"]).mean().round(3))

print("=" * 50)
overlap = set(merged["url"]) & set(dns["url"])
print("Rendu files-la common URLs:", len(overlap))