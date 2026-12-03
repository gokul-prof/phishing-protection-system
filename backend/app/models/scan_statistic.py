from datetime import date

from sqlalchemy import Date, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class ScanStatistic(Base):
    """scan_statistics table: naal-wise, verdict-wise counts (users-a kaattaadhu)."""

    __tablename__ = "scan_statistics"
    __table_args__ = (UniqueConstraint("stat_date", "verdict", name="uq_stat_date_verdict"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    stat_date: Mapped[date] = mapped_column(Date, index=True)
    verdict: Mapped[str] = mapped_column(String(20))
    count: Mapped[int] = mapped_column(Integer, default=0)