import shutil
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]  # project root
ML = ROOT / "ml"
BACKEND = ROOT / "backend"

art = BACKEND / "ml_artifacts"
art.mkdir(parents=True, exist_ok=True)

# 1. Model + feature list + model info
for name in ["best_model.joblib", "feature_columns.json", "model_info.json"]:
    shutil.copy(ML / "models" / name, art / name)
    print("copied:", name)

# 2. Allowlist: Tranco top 100,000 domains (exact host match-ku mattum)
tr = pd.read_csv(ML / "data" / "raw" / "tranco.csv", header=None,
                 names=["rank", "domain"], nrows=100_000)
(art / "allowlist.txt").write_text(
    "\n".join(tr["domain"].str.lower()), encoding="utf-8"
)
print("allowlist.txt:", len(tr), "domains")

# 3. Feature code (training-la use panna adhe file, mismatch aagaadhu)
ml_pkg = BACKEND / "app" / "ml"
ml_pkg.mkdir(parents=True, exist_ok=True)
(ml_pkg / "__init__.py").touch()
shutil.copy(ML / "src" / "url_features.py", ml_pkg / "url_features.py")
print("copied: app/ml/url_features.py")