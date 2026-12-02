import math
import re
from collections import Counter
from urllib.parse import urlsplit

import pandas as pd
import tldextract
from sklearn.model_selection import GroupShuffleSplit

# Internet illama work aaga bundled suffix list use pannum
extractor = tldextract.TLDExtract(suffix_list_urls=())

KEYWORDS = [
    "login", "signin", "verify", "secure", "account", "update", "bank",
    "paypal", "password", "confirm", "webscr", "billing", "wallet", "free",
]
IP_RE = re.compile(r"^\d{1,3}(\.\d{1,3}){3}$")


def entropy(s):
    """Shannon entropy: string evlo random-aa irukku nu alakkum."""
    if not s:
        return 0.0
    counts = Counter(s)
    n = len(s)
    return -sum((c / n) * math.log2(c / n) for c in counts.values())


def extract(url):
    """URL string-a mattum paathu features edukkum. Website-a open pannaadhu (safe)."""
    p = urlsplit("http://" + url)
    host = (p.hostname or "").lower()
    path = p.path or ""
    query = p.query or ""
    ext = extractor(host)
    sub = ext.subdomain
    low = url.lower()
    digits = sum(ch.isdigit() for ch in url)
    host_digits = sum(ch.isdigit() for ch in host)

    return {
        "url_length": len(url),
        "host_length": len(host),
        "path_length": len(path),
        "query_length": len(query),
        "num_dots": url.count("."),
        "num_hyphens": url.count("-"),
        "num_hyphens_host": host.count("-"),
        "num_underscores": url.count("_"),
        "num_slashes": url.count("/"),
        "num_digits": digits,
        "digit_ratio": digits / len(url) if url else 0,
        "digit_ratio_host": host_digits / len(host) if host else 0,
        "num_subdomains": len(sub.split(".")) if sub else 0,
        "tld_length": len(ext.suffix),
        "has_ip_host": int(bool(IP_RE.match(host))),
        "has_at": int("@" in url),
        "num_question": url.count("?"),
        "num_equals": url.count("="),
        "num_ampersand": url.count("&"),
        "num_percent": url.count("%"),
        "num_special_chars": sum(not ch.isalnum() for ch in url),
        "num_path_segments": len([s for s in path.split("/") if s]),
        "keyword_count": sum(low.count(k) for k in KEYWORDS),
        "has_redirect_indicator": int("//" in path or "http" in (path + query).lower()),
        "entropy_url": entropy(url),
        "entropy_host": entropy(host),
    }


print("1. Clean dataset load aaguthu...")
df = pd.read_csv("data/cleaned/urls_clean.csv")
# Oru registered domain-ku max 300 URLs (weebly.com maadhiri platforms dominate aagaama)
MAX_PER_DOMAIN = 300
df["registered_domain"] = df["registered_domain"].fillna("")
key = df["registered_domain"].where(df["registered_domain"] != "", df["host"])
df = df.sample(frac=1, random_state=42)
df = df.groupby(key.loc[df.index], group_keys=False).head(MAX_PER_DOMAIN)
df = df.reset_index(drop=True)
print("   rows (domain cap-ku apram):", len(df))

print("2. Features extract aaguthu...")
feats = pd.DataFrame([extract(u) for u in df["url"]])

# Group = registered domain. IP host-ku (registered domain illa) host-a use pannum
group = df["registered_domain"].fillna("")
group = group.where(group != "", df["host"])

full = pd.concat([df[["url", "label"]], feats], axis=1)
full["group"] = group
full.to_csv("data/features/features_all.csv", index=False)
print("   features:", feats.shape[1], "| saved: data/features/features_all.csv")

print("3. Domain-wise train/test split (80/20)...")
gss = GroupShuffleSplit(n_splits=1, test_size=0.2, random_state=42)
train_idx, test_idx = next(gss.split(full, full["label"], groups=full["group"]))
train = full.iloc[train_idx]
test = full.iloc[test_idx]
train.to_csv("data/features/train.csv", index=False)
test.to_csv("data/features/test.csv", index=False)

print("\n=============== RESULT ===============")
print("Train rows:", len(train), "| Test rows:", len(test))
print("\nTrain label counts:")
print(train["label"].value_counts())
print("\nTest label counts:")
print(test["label"].value_counts())

# Leakage checks
shared_groups = set(train["group"]) & set(test["group"])
shared_urls = set(train["url"]) & set(test["url"])
print("\nLEAKAGE CHECK")
print("Train & Test-la common domains:", len(shared_groups), "(0 irukkanum)")
print("Train & Test-la common URLs   :", len(shared_urls), "(0 irukkanum)")

print("\nTop 10 domains (most URLs):")
print(full["group"].value_counts().head(10))

print("\nFeature summary (label-wise mean, first 12 features):")
cols = list(feats.columns)[:12]
print(full.groupby("label")[cols].mean().round(2).T)