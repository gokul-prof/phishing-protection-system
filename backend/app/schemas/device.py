from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator


class DeviceRegister(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    platform: Literal["android", "ios", "web", "extension"]
    app_version: Optional[str] = Field(default=None, max_length=20)
    push_token: Optional[str] = Field(default=None, max_length=512)

    @field_validator("name")
    @classmethod
    def clean_name(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Device name khaali irukka koodadhu")
        return v


class DeviceOut(BaseModel):
    """push_token intha response-la varaadhu (private)."""

    model_config = ConfigDict(from_attributes=True)

    device_id: str
    name: str
    platform: str
    app_version: Optional[str]
    registered_at: datetime
    last_seen_at: datetime