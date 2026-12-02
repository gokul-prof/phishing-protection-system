import pandas as pd
import tldextract
from urllib.parse import urlsplit

# ---------- Settings ----------
TRANCO_TOP_N = 1_000_000   # Kaggle benign filter-ku: top evlo Tranco domains
ALLOWLIST_N = 100_000      # idhu predict.py allowlist-oda same (info mattum)
LONGTAIL_SAMPLE = 40_000   # rank 100k-1M la irundhu evlo bare domains serkkanum
MAX_PER_HOST = 20          # oru host-ku max evlo URLs
MAX_PER_DOMAIN = 300       # oru registered domain-ku max URLs
SEED = 42

# Internet illama work aaga (bundled suffix list use pannum)
extractor = tldextract.TLDExtract(suffix_list_urls=())


def normalize(u):
    """http://, https://, www., trailing '/' remove pannum."""
    u = str(u).strip()
    low = u.lower()
    if low.startswith("http://"):
        u = u[7:]
    elif low.startswith("https://"):
        u = u[8:]
    if u.lower().startswith("www."):
        u = u[4:]
    return u.rstrip("/")


def analyze(u):
    """(host, has_path, has_query) tharum. Invalid URL na None."""
    try:
        p = urlsplit("http://" + u)
        host = (p.hostname or "").lower()
        if not host or "." not in host:
            return None
        return host, p.path not in ("", "/"), bool(p.query)
    except ValueError:
        return None


def add_columns(df):
    results = df["url"].apply(analyze)
    bad = results.isnull()
    print("   invalid URLs removed:", int(bad.sum()))
    df = df[~bad].copy()
    results = results[~bad]
    df[["host", "has_path", "has_query"]] = pd.DataFrame(results.tolist(), index=df.index)
    df["registered_domain"] = df["host"].apply(lambda h: extractor(h).top_domain_under_public_suffix)
    return df


def cap_per_host(df):
    """Oru host-ku MAX_PER_HOST, oru registered domain-ku MAX_PER_DOMAIN."""
    df = df.sample(frac=1, random_state=SEED)  # shuffle
    df = df.groupby("host", group_keys=False).head(MAX_PER_HOST)
    key = df["registered_domain"].where(df["registered_domain"] != "", df["host"])
    return df.groupby(key, group_keys=False).head(MAX_PER_DOMAIN)


# ---------- 1. Zenodo data ----------
print("1. Zenodo dataset load aaguthu...")
zen = pd.read_csv("data/raw/dns_feature_94k.csv", usecols=["url", "label"])
zen["url"] = zen["url"].apply(normalize)
zen = zen.drop_duplicates(subset="url")

phish = add_columns(zen[zen["label"] == "phishing"][["url"]])
phish["source"] = "zenodo_phishtank"
phish = cap_per_host(phish)
phish_domains = set(phish["registered_domain"])

legit_zen = add_columns(zen[zen["label"] == "legitimate"][["url"]])
legit_zen["source"] = "zenodo_tranco"
print("   phishing (cap-ku apram):", len(phish), "| zenodo legit:", len(legit_zen))

# ---------- 2. Tranco load ----------
print("2. Tranco load aaguthu...")
tr = pd.read_csv("data/raw/tranco.csv", header=None, names=["rank", "domain"], nrows=TRANCO_TOP_N)
tr["domain"] = tr["domain"].str.lower()
tranco_set = set(tr["domain"])
print("   Tranco domains (filter-ku):", len(tranco_set))

# ---------- 3. malicious_phish.csv benign ----------
print("3. malicious_phish.csv benign filter aaguthu (konjam neram aagum)...")
mp = pd.read_csv("data/raw/malicious_phish.csv")
mp = mp[mp["type"] == "benign"][["url"]].copy()
mp["url"] = mp["url"].apply(normalize)
mp = mp.drop_duplicates(subset="url")
mp = add_columns(mp)
before = len(mp)
mp = mp[mp["registered_domain"].str.lower().isin(tranco_set)].copy()
print(f"   benign: {before} -> {len(mp)} (Tranco top {TRANCO_TOP_N}-la irukkuradhu mattum)")
mp["source"] = "kaggle_benign_tranco_filtered"
mp = cap_per_host(mp)
print("   cap-ku apram:", len(mp))

# ---------- 3b. Long-tail legit domains (Tranco rank 100k-1M) ----------
print("3b. Long-tail legit domains (rank 100k-1M)...")
tail = tr.iloc[ALLOWLIST_N:].copy()
tail = tail.sample(n=min(LONGTAIL_SAMPLE, len(tail)), random_state=SEED)
tail["url"] = tail["domain"].apply(normalize)
tail = add_columns(tail[["url"]])
# Phishing data-la irukkura domains-a tail-la irundhu remove pannuvom (label conflict thavirkka)
tail = tail[~tail["registered_domain"].isin(phish_domains)].copy()
tail["source"] = "tranco_longtail"
print("   long-tail legit domains:", len(tail))

# ---------- 4. Legitimate pool: path ratio match pannu ----------
P = len(phish)
frac_path = phish["has_path"].mean()
n_path = int(P * frac_path)
n_nopath = P - n_path
print(f"4. Phishing-la path irukkura %: {frac_path:.3f} -> legit-ku path-oda {n_path}, path illama {n_nopath} vendum")

pool = pd.concat([legit_zen, mp, tail], ignore_index=True)
pool = pool.drop_duplicates(subset="url")
pool = cap_per_host(pool)  # domain cap-a path split panna MUNNADIYE apply pannum
pool_path = pool[pool["has_path"]]
pool_nopath = pool[~pool["has_path"]]
print("   available -> path-oda:", len(pool_path), "| path illama:", len(pool_nopath))

if len(pool_path) < n_path:
    print("   WARNING: path-oda legit URLs kammi. Ellathaiyum use pannren.")
if len(pool_nopath) < n_nopath:
    print("   WARNING: path illaadha legit URLs kammi. Ellathaiyum use pannren.")

legit = pd.concat([
    pool_path.sample(n=min(n_path, len(pool_path)), random_state=SEED),
    pool_nopath.sample(n=min(n_nopath, len(pool_nopath)), random_state=SEED),
])

# ---------- 5. Final dataset ----------
phish["label"] = 1
legit["label"] = 0
final = pd.concat([phish, legit], ignore_index=True).sample(frac=1, random_state=SEED)
final = final[["url", "label", "host", "registered_domain", "has_path", "has_query", "source"]]
final.to_csv("data/cleaned/urls_clean.csv", index=False)

print("\n==================== FINAL ====================")
print("Saved: data/cleaned/urls_clean.csv")
print("Total rows:", len(final))
print("\nLabel counts (1=phishing, 0=legitimate):")
print(final["label"].value_counts())
print("\nPath irukkura % (label-wise):")
print(final.groupby("label")["has_path"].mean().round(3))
print("\nQuery irukkura % (label-wise):")
print(final.groupby("label")["has_query"].mean().round(3))
print("\nHost-la hyphen irukkura % (label-wise):")
print(final.groupby("label")["host"].apply(lambda s: s.str.contains("-").mean()).round(3))
print("\nSource counts:")
print(final.groupby(["label", "source"]).size())
print("\nTop 8 hosts PHISHING:")
print(final[final["label"] == 1]["host"].value_counts().head(8))
print("\nTop 8 hosts LEGIT:")
print(final[final["label"] == 0]["host"].value_counts().head(8))
print("\nPhishing sample:")
print(final[final["label"] == 1]["url"].sample(8, random_state=1).to_string())
print("\nLegit sample:")
print(final[final["label"] == 0]["url"].sample(8, random_state=1).to_string())