from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field


class ProtectionStatus(BaseModel):
    enabled: bool
    block_phishing: bool
    notify_suspicious: bool
    updated_at: Optional[datetime]
    device_count: int
    note: str = (
        "This is your protection preference. Your phone or browser app reads it "
        "and starts the platform-specific protection."
    )


class ProtectionPreferencesUpdate(BaseModel):
    block_phishing: Optional[bool] = None
    notify_suspicious: Optional[bool] = None


class ThreatBlocklistOut(BaseModel):
    blocked_hosts: list[str]
    allowlisted_hosts: list[str]
    count: int
    updated_at: datetime


class ProtectionEventIn(BaseModel):
    domain: str = Field(min_length=3, max_length=255)
    action: Literal["blocked", "warned"]
    reason: str = Field(default="Background protection", max_length=100)
    timestamp_ms: int = Field(ge=0)


class ProtectionEventSyncRequest(BaseModel):
    source: Literal["android_vpn", "ios_safari", "chrome_extension"] = "android_vpn"
    events: list[ProtectionEventIn] = Field(min_length=1, max_length=50)


class ProtectionEventSyncOut(BaseModel):
    recorded: int
    skipped: int