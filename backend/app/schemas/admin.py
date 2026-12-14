from datetime import date, datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field


class AdminUserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: str
    full_name: str
    role: str
    is_active: bool
    created_at: datetime


class AdminUserUpdate(BaseModel):
    is_active: Optional[bool] = None
    role: Optional[Literal["user", "admin"]] = None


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


class AdminThreatCreate(BaseModel):
    host: str = Field(min_length=3, max_length=255)
    source: Literal["admin", "phishtank", "urlhaus", "model_detection"] = "admin"
    confidence: Optional[float] = Field(default=0.95, ge=0.0, le=1.0)
    status: Literal["active", "false_positive", "expired"] = "active"


class AdminThreatUpdate(BaseModel):
    status: Optional[Literal["active", "false_positive", "expired"]] = None
    source: Optional[Literal["admin", "phishtank", "urlhaus", "model_detection"]] = None
    confidence: Optional[float] = Field(default=None, ge=0.0, le=1.0)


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


class RegisterCurrentModelRequest(BaseModel):
    version: Optional[str] = Field(default=None, max_length=30)
    activate: bool = True
    notes: Optional[str] = Field(default=None, max_length=255)


class DatasetFileInfo(BaseModel):
    name: str
    stage: str
    size_bytes: int
    rows: Optional[int] = None
    legitimate_rows: Optional[int] = None
    phishing_rows: Optional[int] = None


class ModelBenchmarkRow(BaseModel):
    model: str
    accuracy: float
    precision: float
    recall: float
    f1: float
    roc_auc: float
    fpr: float


class ChartInfo(BaseModel):
    category: Literal["eda", "model"]
    filename: str
    title: str


class DatasetOverviewOut(BaseModel):
    available: bool
    files: list[DatasetFileInfo]
    sources: dict[str, int]
    path_balance: dict[str, int]
    feature_count: int
    cv_benchmarks: list[ModelBenchmarkRow]
    test_benchmarks: list[ModelBenchmarkRow]
    charts: list[ChartInfo]
    notes_markdown: Optional[str] = None
