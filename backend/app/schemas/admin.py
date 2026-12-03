from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict


class AdminUserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: str
    full_name: str
    role: str
    is_active: bool
    created_at: datetime


class AdminUserPage(BaseModel):
    items: list[AdminUserOut]
    total: int
    page: int
    page_size: int


class ThreatOut(BaseModel):
    host: str
    detections: int
    last_detected: Optional[datetime]
    max_risk_score: Optional[float]


class ThreatPage(BaseModel):
    items: list[ThreatOut]
    total: int
    page: int
    page_size: int


class StatisticsOut(BaseModel):
    total_users: int
    active_users: int
    total_devices: int
    total_scans: int
    scans_by_verdict: dict[str, int]
    scans_last_24h: int
    total_alerts: int
    unread_alerts: int


class ModelVersionOut(BaseModel):
    version: str
    model_name: str
    threshold: float
    selected_by: Optional[str]
    train_rows: Optional[int]
    test_metrics: dict
    model_file_modified: Optional[datetime]
