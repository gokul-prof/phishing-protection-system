import matplotlib
matplotlib.use("Agg")  # window open aagaama direct-aa PNG save pannum
import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns

OUT = "reports/eda/"
import os
os.makedirs(OUT, exist_ok=True)

sns.set_theme(style="whitegrid")
df = pd.read_csv("data/features/features_all.csv")
df["class"] = df["label"].map({0: "Legitimate", 1: "Phishing"})
palette = {"Legitimate": "#2e7d32", "Phishing": "#c62828"}

# 1. Class distribution
plt.figure(figsize=(5, 4))
ax = sns.countplot(data=df, x="class", hue="class", palette=palette, legend=False)
for c in ax.containers:
    ax.bar_label(c)
plt.title("Phishing vs Legitimate URLs")
plt.tight_layout()
plt.savefig(OUT + "01_class_distribution.png", dpi=150)
plt.close()

# 2. Feature distributions (label-wise)
for name, xmax in [("url_length", 150), ("host_length", 60), ("num_digits", 30), ("entropy_url", None)]:
    plt.figure(figsize=(7, 4))
    data = df if xmax is None else df[df[name] <= xmax]
    sns.histplot(data=data, x=name, hue="class", palette=palette, bins=40, element="step", stat="density", common_norm=False)
    plt.title(f"{name} distribution")
    plt.tight_layout()
    plt.savefig(OUT + f"02_{name}.png", dpi=150)
    plt.close()

# 3. Keyword count & subdomains (bar of means)
means = df.groupby("class")[["keyword_count", "num_subdomains", "num_hyphens_host", "has_ip_host", "has_at"]].mean().T
means.plot(kind="bar", figsize=(8, 4), color=[palette["Legitimate"], palette["Phishing"]])
plt.title("Average value of suspicious features")
plt.xticks(rotation=30, ha="right")
plt.tight_layout()
plt.savefig(OUT + "03_suspicious_features.png", dpi=150)
plt.close()

# 4. Correlation heatmap
feat_cols = [c for c in df.columns if c not in ("url", "label", "group", "class")]
corr = df[feat_cols + ["label"]].corr()
plt.figure(figsize=(14, 11))
sns.heatmap(corr, cmap="coolwarm", center=0, square=True, cbar_kws={"shrink": 0.6})
plt.title("Feature correlation (label = target)")
plt.tight_layout()
plt.savefig(OUT + "04_correlation.png", dpi=150)
plt.close()

# 5. Top domains
top = df["group"].value_counts().head(15)
plt.figure(figsize=(8, 5))
sns.barplot(x=top.values, y=top.index, color="#546e7a")
plt.title("Top 15 domains (max 300 URLs each)")
plt.tight_layout()
plt.savefig(OUT + "05_top_domains.png", dpi=150)
plt.close()

# Text summary
print("Class counts:")
print(df["class"].value_counts())
print("\nPath irukkura % (label-wise):")
print((df["path_length"] > 1).groupby(df["class"]).mean().round(3))
print("\nTarget-oda adhigama correlate aagura top 8 features:")
print(corr["label"].drop("label").abs().sort_values(ascending=False).head(8).round(3))
print("\nPNG graphs saved in:", OUT)