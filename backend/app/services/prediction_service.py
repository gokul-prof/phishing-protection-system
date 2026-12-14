import json
from functools import lru_cache
from pathlib import Path

import joblib
import pandas as pd

from app.ml.url_features import extract, get_host, normalize

ARTIFACT_DIR = Path(__file__).resolve().parents[2] / "ml_artifacts"
DISCLAIMER = (
    "Risk score is an estimate from the URL text only. "
    "It is not a guarantee that a site is safe or malicious."
)


class InvalidURLError(ValueError):
    pass


class PredictionService:
    def __init__(self):
        self.model = joblib.load(ARTIFACT_DIR / "best_model.joblib")
        self.features = json.loads((ARTIFACT_DIR / "feature_columns.json").read_text())
        self.info = json.loads((ARTIFACT_DIR / "model_info.json").read_text())
        self.phishing_thr = float(self.info["threshold"])
        self.suspicious_thr = min(0.5, self.phishing_thr)
        allow = (ARTIFACT_DIR / "allowlist.txt").read_text(encoding="utf-8").split()
        self.allowlist = set(allow)

    def predict(self, url: str) -> dict:
        norm = normalize(url)
        try:
            host = get_host(norm)
        except ValueError:
            raise InvalidURLError("URL parse aagala")
        if not host or "." not in host:
            raise InvalidURLError("Valid URL illa")

        # Popular domain: EXACT host match mattum (subdomain allowlist-la varaadhu)
        if host in self.allowlist:
            return self._result(url, host, "legitimate", 0.0, "Popular domain allowlist-la irukku")

        try:
            feats = pd.DataFrame([extract(norm)])[self.features]
        except ValueError:
            raise InvalidURLError("URL parse aagala")

        score = float(self.model.predict_proba(feats)[0, 1])
        if score >= self.phishing_thr:
            verdict = "phishing"
        elif score >= self.suspicious_thr:
            verdict = "suspicious"
        else:
            verdict = "legitimate"
        return self._result(url, host, verdict, round(score, 3), "ML model")

    def _result(self, url, host, verdict, score, reason):
        return {
            "url": url,
            "host": host,
            "verdict": verdict,
            "risk_score": score,
            "reason": reason,
            "model_name": self.info["model_name"],
            "disclaimer": DISCLAIMER,
        }


@lru_cache
def get_prediction_service() -> PredictionService:
    """Model oru thadava mattum load aagum, apram reuse aagum."""
    return PredictionService()


def reload_prediction_service() -> None:
    get_prediction_service.cache_clear()