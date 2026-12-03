import time
from collections import defaultdict, deque
from threading import Lock

from fastapi import HTTPException, Request

from app.core.config import settings


class SlidingWindowLimiter:
    """Memory-la irukkura simple sliding-window limiter (oru server process-ku)."""

    def __init__(self):
        self.hits: dict[str, deque] = defaultdict(deque)
        self.lock = Lock()

    def check(self, key: str, limit: int, window: int) -> tuple[bool, int]:
        now = time.monotonic()
        with self.lock:
            q = self.hits[key]
            while q and q[0] <= now - window:
                q.popleft()
            if len(q) >= limit:
                retry_after = int(window - (now - q[0])) + 1
                return False, retry_after
            q.append(now)
            return True, 0


limiter = SlidingWindowLimiter()


def rate_limit(name: str, limit: int, window: int = 60):
    """Route-ku dependency-aa use pannalaam: dependencies=[Depends(rate_limit('login', 10))]"""

    def dependency(request: Request):
        if not settings.rate_limit_enabled:
            return
        ip = request.client.host if request.client else "unknown"
        ok, retry_after = limiter.check(f"{name}:{ip}", limit, window)
        if not ok:
            raise HTTPException(
                status_code=429,
                detail="Too many requests. Please try again later.",
                headers={"Retry-After": str(retry_after)},
            )

    return dependency