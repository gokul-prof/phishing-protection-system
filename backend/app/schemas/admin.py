from datetime import date, datetime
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
    model_config = ConfigDict(from_attributes=True)

    host: str
    source: str
    status: str
    detections: int
    confidence: Optional[float]
    first_seen_at: datetime
    last_seen_at: datetime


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


class DailyStat(BaseModel):
    stat_date: date
    legitimate: int
    suspicious: int
    phishing: int


class AuditLogOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: Optional[int]
    action: str
    target: Optional[str]
    ip_address: Optional[str]
    detail: Optional[str]
    created_at: datetime


class AuditLogPage(BaseModel):
    items: list[AuditLogOut]
    total: int
    page: int
    page_size: int


class ModelVersionOut(BaseModel):
    version: str
    model_name: str
    threshold: float
    train_rows: Optional[int]
    test_metrics: dict
    artifact_sha256: Optional[str]
    is_active: bool
    is_serving: bool
    notes: Optional[str]
    created_at: Optional[datetime]
