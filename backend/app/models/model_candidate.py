from datetime import datetime
from typing import Optional

from sqlalchemy import Boolean, DateTime, Float, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base
from app.models.user import utcnow


class ModelCandidate(Base):
    """model_candidates table: candidate evaluations gated before production promotion."""

    __tablename__ = "model_candidates"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    candidate_id: Mapped[str] = mapped_column(String(40), unique=True, index=True)
    model_name: Mapped[str] = mapped_column(String(50))
    dataset_source: Mapped[str] = mapped_column(String(255))
    dataset_sha256: Mapped[str] = mapped_column(String(64))
    train_rows: Mapped[int] = mapped_column(Integer)
    test_rows: Mapped[int] = mapped_column(Integer)
    threshold: Mapped[float] = mapped_column(Float)
    candidate_metrics_json: Mapped[str] = mapped_column(Text)
    prod_metrics_json: Mapped[str] = mapped_column(Text)
    passed_gate: Mapped[bool] = mapped_column(Boolean, default=False, index=True)
    gate_reason: Mapped[str] = mapped_column(String(255))
    status: Mapped[str] = mapped_column(String(20), default="evaluated", index=True)
    artifact_dir: Mapped[str] = mapped_column(String(255))
    created_by: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    promoted_by: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    promoted_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)
