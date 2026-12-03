from datetime import datetime
from typing import Optional

from sqlalchemy import DateTime, Float, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base
from app.models.user import utcnow


class ThreatEntry(Base):
    """threat_database table: theriyaadha phishing hosts."""

    __tablename__ = "threat_database"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    host: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    # model_detection / phishtank / urlhaus / admin
    source: Mapped[str] = mapped_column(String(30), index=True)
    confidence: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    # active / false_positive / expired
    status: Mapped[str] = mapped_column(String(20), default="active", index=True)
    detections: Mapped[int] = mapped_column(Integer, default=1)
    first_seen_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    last_seen_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)