from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict


class ScanOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    scan_id: str
    url: str
    host: str
    verdict: str
    risk_score: Optional[float]
    reason: str
    model_name: str
    created_at: datetime


class HistoryPage(BaseModel):
    items: list[ScanOut]
    total: int
    page: int
    page_size: int


class AlertOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    scan_id: str
    severity: str
    title: str
    message: str
    is_read: bool
    created_at: datetime


class AlertPage(BaseModel):
    items: list[AlertOut]
    total: int
    page: int
    page_size: int
