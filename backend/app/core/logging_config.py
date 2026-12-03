import logging
import logging.handlers
from pathlib import Path

from app.core.config import settings


def setup_logging() -> None:
    log_dir = Path(__file__).resolve().parents[2] / "logs"
    log_dir.mkdir(exist_ok=True)

    logger = logging.getLogger("app")
    if logger.handlers:  # reload-la thirumba add aagaama
        return
    logger.setLevel(settings.log_level.upper())
    logger.propagate = False

    fmt = logging.Formatter("%(asctime)s %(levelname)s %(name)s %(message)s")

    console = logging.StreamHandler()
    console.setFormatter(fmt)
    logger.addHandler(console)

    file_handler = logging.handlers.RotatingFileHandler(
        log_dir / "app.log", maxBytes=1_000_000, backupCount=3, encoding="utf-8"
    )
    file_handler.setFormatter(fmt)
    logger.addHandler(file_handler)