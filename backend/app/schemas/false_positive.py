from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator


class FalsePositiveCreate(BaseModel):
    scan_id: str = Field(min_length=32, max_length=32, pattern="^[0-9a-f]{32}$")
    comment: Optional[str] = Field(default=None, max_length=500)

    @field_validator("comment")
    @classmethod
    def clean_comment(cls, v):
        if v is None:
            return None
        v = v.strip()
        return v or None


class FalsePositiveOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    report_id: str
    scan_id: str
    host: str
    comment: Optional[str]
    status: str
    created_at: datetime
    reviewed_at: Optional[datetime]


class FalsePositivePage(BaseModel):
    items: list[FalsePositiveOut]
    total: int
    page: int
    page_size: int


class AdminFalsePositiveOut(FalsePositiveOut):
    user_id: int
    reviewed_by: Optional[int]


class AdminFalsePositivePage(BaseModel):
    items: list[AdminFalsePositiveOut]
    total: int
    page: int
    page_size: int


class ReviewRequest(BaseModel):
    decision: Literal["approved", "rejected"]