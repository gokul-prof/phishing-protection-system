from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator


class DetectRequest(BaseModel):
    url: str = Field(min_length=3, max_length=2048, examples=["https://example.com/login"])

    @field_validator("url")
    @classmethod
    def clean_url(cls, v: str) -> str:
        v = v.strip()
        if any(ch.isspace() or ord(ch) < 32 for ch in v):
            raise ValueError("URL-la space or control characters irukka koodadhu")
        if len(v) < 3:
            raise ValueError("URL romba chinnadhu")
        return v


class DetectResponse(BaseModel):
    url: str
    host: str
    verdict: Literal["legitimate", "suspicious", "phishing"]
    risk_score: Optional[float]
    reason: str
    model_name: str
    disclaimer: str