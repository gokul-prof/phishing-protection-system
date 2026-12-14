from datetime import datetime
from typing import Any, Literal, Optional

from pydantic import BaseModel, Field, field_validator

from app.schemas.detect import clean_url_value


class DomainAnalyzeRequest(BaseModel):
    url: str = Field(min_length=3, max_length=2048)
    include_live_inspection: bool = True
    include_page_fetch: bool = False

    @field_validator("url")
    @classmethod
    def clean_url(cls, v: str) -> str:
        return clean_url_value(v)


class DeepAnalyzeRequest(BaseModel):
    url: str = Field(min_length=3, max_length=2048)
    include_live_inspection: bool = True
    include_page_fetch: bool = True

    @field_validator("url")
    @classmethod
    def clean_url(cls, v: str) -> str:
        return clean_url_value(v)


class DomainAnalyzeResponse(BaseModel):
    url: str
    host: str
    verdict: Literal["legitimate", "suspicious", "phishing"]
    risk_score: Optional[float]
    reason: str
    model_name: str
    disclaimer: str
    scan_id: Optional[str] = None
    is_duplicate: bool = False
    previous_scan_id: Optional[str] = None
    previous_scanned_at: Optional[datetime] = None
    emergency_alert: bool = False
    https_submitted: bool
    url_signals: dict[str, Any]
    reputation: dict[str, Any]
    blocklist_match: dict[str, Any]
    live_inspection_status: str
    dns: Optional[dict[str, Any]] = None
    ssl: Optional[dict[str, Any]] = None
    domain_age: Optional[dict[str, Any]] = None
    redirects: Optional[dict[str, Any]] = None
    page_analysis: Optional[dict[str, Any]] = None
    risk_factors: list[str]
    safety_explanation: str
    multilingual_summary: dict[str, str]
    voice_alert_text: Optional[str] = None


class MessageAnalyzeRequest(BaseModel):
    channel: Literal["email", "sms", "chat"] = "sms"
    text: str = Field(min_length=3, max_length=10000)

    @field_validator("text")
    @classmethod
    def clean_text(cls, v: str) -> str:
        cleaned = v.strip()
        if not cleaned:
            raise ValueError("Message text cannot be empty")
        return cleaned


class ExtractedLinkVerdict(BaseModel):
    url: str
    host: Optional[str] = None
    verdict: Optional[Literal["legitimate", "suspicious", "phishing"]] = None
    risk_score: Optional[float] = None
    reason: str
    scan_id: Optional[str] = None
    is_duplicate: bool = False
    error: Optional[str] = None


class MessageAnalyzeResponse(BaseModel):
    channel: Literal["email", "sms", "chat"]
    extracted_urls_count: int
    overall_verdict: Literal["legitimate", "suspicious", "phishing"]
    emergency_alert: bool
    social_engineering_cues: list[str]
    links: list[ExtractedLinkVerdict]
    safety_explanation: str
    multilingual_summary: dict[str, str]
    voice_alert_text: Optional[str] = None
