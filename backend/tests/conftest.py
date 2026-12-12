import os

import pytest


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    # The limiter keeps per-IP counters in memory; TestClient always uses one IP.
    if os.getenv("DATABASE_URL"):
        from app.main import limiter

        limiter.reset()
    yield
