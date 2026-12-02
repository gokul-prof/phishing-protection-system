from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.routes import detect, health
from app.core.config import settings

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
app.include_router(detect.router, prefix="/api")