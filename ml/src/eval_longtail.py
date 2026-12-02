import json

import joblib
import pandas as pd

from url_features import extract, normalize

model = joblib.load("models/best_model.joblib")
FEATURES = json.load(open("models/feature_columns.json"))
info = json.load(open("models/model_info.json"))
THR = info["threshold"]

# Tranco rank 100k-1M (allowlist-la illaadha long-tail domains)
tr = pd.read_csv("data/raw/tranco.csv", header=None, names=["rank", "domain"])
tail = tr.iloc[100_000:].copy()
tail["domain"] = tail["domain"].str.lower()

# Training-la use pannina domains-a remove pannuvom
used = pd.read_csv("data/cleaned/urls_clean.csv")
used_domains = set(used["registered_domain"].dropna())
tail = tail[~tail["domain"].isin(used_domains)]

sample = tail.sample(n=5000, random_state=7)

rows = []
for d in sample["domain"]:
    try:
        f = extract(normalize(d))
    except ValueError:
        continue
    f["domain"] = d
    rows.append(f)

df = pd.DataFrame(rows)
df["score"] = model.predict_proba(df[FEATURES])[:, 1]
df["flag_phish"] = df["score"] >= THR
df["flag_susp"] = df["score"] >= 0.5
df["has_hyphen"] = df["domain"].str.contains("-")
df["has_digit"] = df["domain"].str.contains(r"\d")
df["tld"] = df["domain"].str.rsplit(".", n=1).str[-1]

print(f"Fresh long-tail legit domains tested: {len(df)}")
print(f"Phishing nu flag (>= {THR}): {df['flag_phish'].mean():.3f}")
print(f"Suspicious+ nu flag (>= 0.5): {df['flag_susp'].mean():.3f}")

print("\nHyphen irukkura / illaadha domains-la phishing flag %:")
print(df.groupby("has_hyphen")["flag_phish"].agg(["mean", "count"]).round(3))

print("\nDigit irukkura / illaadha domains-la phishing flag %:")
print(df.groupby("has_digit")["flag_phish"].agg(["mean", "count"]).round(3))

print("\nTop 10 TLDs-la phishing flag %:")
top = df["tld"].value_counts().head(10).index
print(df[df["tld"].isin(top)].groupby("tld")["flag_phish"].agg(["mean", "count"]).round(3))

print("\nPhishing nu flag aana 15 domains (random):")
flagged = df[df["flag_phish"]]
print(flagged.sample(min(15, len(flagged)), random_state=1)[["domain", "score"]].round(3).to_string())

print("\nLegitimate nu pass aana 10 domains (random):")
passed = df[~df["flag_susp"]]
print(passed.sample(min(10, len(passed)), random_state=1)[["domain", "score"]].round(3).to_string())