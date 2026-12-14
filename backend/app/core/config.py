from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "Phishing Protection API"
    app_version: str = "1.0.0"
    debug: bool = False
    allowed_origins: str = "http://localhost:3000,http://localhost:5173"

    # Default illa: SECRET_KEY illana app start aagaadhu (security)
    secret_key: str = Field(min_length=32)
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 60
    database_url: str = "sqlite:///./phishing.db"

    rate_limit_enabled: bool = True
    log_level: str = "INFO"

    # Phase 10A/D: Isolated inspection worker & threat intelligence feeds
    inspector_service_url: str = ""
    inspector_token: str = ""
    urlhaus_feed_url: str = "https://urlhaus.abuse.ch/downloads/text_online/"
    urlhaus_auth_key: str = ""
    phishtank_feed_url: str = ""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def origins_list(self) -> list[str]:
        return [o.strip() for o in self.allowed_origins.split(",") if o.strip()]


settings = Settings()