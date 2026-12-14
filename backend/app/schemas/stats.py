from datetime import date

from pydantic import BaseModel


class MyStats(BaseModel):
    total_scans: int
    scans_by_verdict: dict[str, int]
    scans_last_7_days: int
    unread_alerts: int


class UserDailyStat(BaseModel):
    stat_date: date
    legitimate: int
    suspicious: int
    phishing: int
