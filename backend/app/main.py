import logging
import time
import uuid

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app import models  # noqa: F401  (tables register aaga)
from app.api.routes import (
    admin,
    admin_false_positives,
    admin_model_updates,
    admin_models,
    admin_threat_intel,
    alerts,
    analyze,
    auth,
    detect,
    devices,
    false_positives,
    health,
    history,
    protection,
    reports,
    stats,
)
from app.core.config import settings
from app.core.database import IS_SQLITE, Base, engine
from app.core.logging_config import setup_logging

setup_logging()
logger = logging.getLogger("app.request")

# SQLite (tests / quick dev) na tables auto create.
# MySQL na Alembic migrations use pannum: alembic upgrade head
if IS_SQLITE:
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


@app.middleware("http")
async def request_middleware(request: Request, call_next):
    """Request ID, logging (query string illama), security headers."""
    request_id = uuid.uuid4().hex[:12]
    request.state.request_id = request_id
    start = time.perf_counter()
    try:
        response = await call_next(request)
    except Exception:
        logger.exception(
            "request_id=%s %s %s -> unhandled error", request_id, request.method, request.url.path
        )
        raise

    ms = (time.perf_counter() - start) * 1000
    logger.info(
        "request_id=%s %s %s %s %.0fms",
        request_id, request.method, request.url.path, response.status_code, ms,
    )
    response.headers["X-Request-ID"] = request_id
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    if request.url.path.startswith("/api"):
        response.headers["Cache-Control"] = "no-store"
    return response


@app.exception_handler(RequestValidationError)
async def validation_handler(request: Request, exc: RequestValidationError):
    """Default handler user anuppina value-va echo pannum (password). Idhu adhai remove pannum."""
    errors = [{"loc": list(e["loc"]), "msg": e["msg"], "type": e["type"]} for e in exc.errors()]
    return JSONResponse(status_code=422, content={"detail": errors})


@app.exception_handler(Exception)
async def unhandled_handler(request: Request, exc: Exception):
    """Unexpected error: details user-ku pogaadhu, log-la mattum."""
    request_id = getattr(request.state, "request_id", None)
    return JSONResponse(
        status_code=500,
        content={"detail": "Internal server error", "request_id": request_id},
    )


app.include_router(health.router, prefix="/api")
app.include_router(auth.router, prefix="/api")
app.include_router(detect.router, prefix="/api")
app.include_router(history.router, prefix="/api")
app.include_router(alerts.router, prefix="/api")
app.include_router(protection.router, prefix="/api")
app.include_router(devices.router, prefix="/api")
app.include_router(reports.router, prefix="/api")
app.include_router(false_positives.router, prefix="/api")
app.include_router(stats.router, prefix="/api")
app.include_router(admin.router, prefix="/api")
app.include_router(admin_false_positives.router, prefix="/api")
app.include_router(admin_models.router, prefix="/api")
app.include_router(admin_model_updates.router, prefix="/api")
app.include_router(admin_threat_intel.router, prefix="/api")
app.include_router(analyze.router, prefix="/api")
