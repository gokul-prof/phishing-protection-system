from datetime import datetime
from typing import Optional

from pydantic import BaseModel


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