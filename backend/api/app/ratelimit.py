import time
from collections import defaultdict, deque
from threading import Lock

from fastapi import Depends, HTTPException, status

from .auth import User, current_user
from .config import Settings, get_settings

# In-process sliding window. Run one worker per container, or swap for Redis
# when scaling horizontally (docs/ARCHITECTURE.md).
_hits: dict[str, deque[float]] = defaultdict(deque)
_lock = Lock()


def rate_limited_user(user: User = Depends(current_user), settings: Settings = Depends(get_settings)) -> User:
    now = time.monotonic()
    with _lock:
        q = _hits[user.id]
        while q and now - q[0] > 60:
            q.popleft()
        if len(q) >= settings.rate_limit_per_minute:
            raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many requests", headers={"Retry-After": "60"})
        q.append(now)
    return user
