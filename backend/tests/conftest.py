import os

# App import aagurathukku MUNNADI set pannanum
os.environ["DATABASE_URL"] = "sqlite:///./test_phishing.db"
os.environ.setdefault("SECRET_KEY", "test-secret-key-for-pytest-only-1234567890")
# Neraiya tests oru IP-la irundhu varudhu, adhunaala default-aa limiter off
os.environ["RATE_LIMIT_ENABLED"] = "false"

import pytest


@pytest.fixture(scope="session", autouse=True)
def cleanup_test_db():
    yield
    from app.core.database import engine

    engine.dispose()
    try:
        os.remove("test_phishing.db")
    except OSError:
        pass