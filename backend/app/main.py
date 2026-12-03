from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app import models  # noqa: F401  (tables register aaga)
from app.api.routes import alerts, auth, detect, devices, health, history, protection
from app.core.config import settings
from app.core.database import Base, engine

# Dev-ku: tables auto create. Phase 5-la migrations (Alembic) use pannuvom.
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title=settings.app_name,
    version=settings.app_version,
    description="AI-Based Phishing Website Detection & Automatic Protection System",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.origins_list,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PATCH", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
)

app.include_router(health.router, prefix="/api")
app.include_router(auth.router, prefix="/api")
app.include_router(detect.router, prefix="/api")
app.include_router(history.router, prefix="/api")
app.include_router(alerts.router, prefix="/api")
app.include_router(protection.router, prefix="/api")
app.include_router(devices.router, prefix="/api")