from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator


def clean_url_value(v: str) -> str:
    v = v.strip()
    if any(ch.isspace() or ord(ch) < 32 for ch in v):
        raise ValueError("URL-la space or control characters irukka koodadhu")
    if len(v) < 3 or len(v) > 2048:
        raise ValueError("URL length 3 to 2048 characters irukkanum")
    return v


class DetectRequest(BaseModel):
    url: str = Field(min_length=3, max_length=2048, examples=["https://example.com/login"])

    @field_validator("url")
    @classmethod
    def clean_url(cls, v: str) -> str:
        return clean_url_value(v)


class DetectResponse(BaseModel):
    url: str
    host: str
    verdict: Literal["legitimate", "suspicious", "phishing"]
    risk_score: Optional[float]
    reason: str
    model_name: str
    disclaimer: str
    scan_id: Optional[str] = None  # login pannina user-ku mattum varum
    is_duplicate: bool = False
    previous_scan_id: Optional[str] = None
    previous_scanned_at: Optional[datetime] = None


class BatchRequest(BaseModel):
    urls: list[str] = Field(min_length=1, max_length=20)

    @field_validator("urls")
    @classmethod
    def clean_urls(cls, v: list[str]) -> list[str]:
        return [clean_url_value(u) for u in v]


class BatchItem(BaseModel):
    url: str
    result: Optional[DetectResponse] = None
    error: Optional[str] = None


class BatchResponse(BaseModel):
    results: list[BatchItem]
