from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from app.core.config import settings

IS_SQLITE = settings.database_url.startswith("sqlite")

# SQLite-ku mattum thevai
connect_args = {"check_same_thread": False} if IS_SQLITE else {}
engine_kwargs = {"pool_pre_ping": True}
if not IS_SQLITE:
    # MySQL idle connections-a close pannum, adhunaala 1 hour-ku oru thadava refresh
    engine_kwargs["pool_recycle"] = 3600

engine = create_engine(settings.database_url, connect_args=connect_args, **engine_kwargs)
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)


class Base(DeclarativeBase):
    pass


def get_db():
    """Ovvoru request-kum oru DB session, mudinjathum close aagum."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()