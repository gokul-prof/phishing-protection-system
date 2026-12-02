import pandas as pd

df = pd.read_csv("data/features/features_all.csv")
df["class"] = df["label"].map({0: "Legitimate", 1: "Phishing"})

df["ends_with_slash"] = df["url"].str.endswith("/")
df["root_slash_only"] = df["url"].str.count("/").eq(1) & df["ends_with_slash"]
df["real_path"] = df["url"].apply(lambda u: "/" in u and u.split("/", 1)[1] != "")

print("URL '/'-la mudiyuradhu % (label-wise):")
print(df.groupby("class")["ends_with_slash"].mean().round(3))

print("\nHost + '/' mattum (vera path illa) % (label-wise):")
print(df.groupby("class")["root_slash_only"].mean().round(3))

print("\nUnmaiyaana path (root '/' thavira) irukkura % (label-wise):")
df["real_path2"] = df["url"].apply(lambda u: u.split("/", 1)[1].strip("/") != "" if "/" in u else False)
print(df.groupby("class")["real_path2"].mean().round(3))