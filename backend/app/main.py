from __future__ import annotations

import base64
import json
import logging
from time import perf_counter
from datetime import datetime, timedelta, timezone
from uuid import UUID, uuid4

import jwt
from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from slowapi import Limiter
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from .core.config import Settings, get_settings
from .core.crypto import FieldCipher

logger = logging.getLogger("sick_of_football")
limiter = Limiter(key_func=get_remote_address)

def create_access_token(user_id: UUID, settings: Settings) -> str:
    now = datetime.now(timezone.utc)
    return jwt.encode(
        {"sub": str(user_id), "iat": now, "nbf": now,
         "exp": now + timedelta(minutes=settings.access_token_ttl_min),
         "iss": settings.jwt_issuer, "aud": settings.jwt_audience,
         "jti": uuid4().hex, "typ": "access"},
        settings.jwt_secret.get_secret_value(), algorithm="HS256",
    )

def cipher_from_settings(settings: Settings) -> FieldCipher:
    keys = json.loads(settings.data_encryption_keys.get_secret_value())
    return FieldCipher({int(k): base64.b64decode(v) for k, v in keys.items()},
                       settings.active_encryption_key_id)

# API9: no public Swagger/OpenAPI schema in production.
_no_docs = {"docs_url": None, "redoc_url": None, "openapi_url": None} if get_settings().env == "prod" else {}
app = FastAPI(title="Sick of Football API", version="2.0.0", **_no_docs)
app.state.limiter = limiter

@app.exception_handler(RateLimitExceeded)
async def rate_limit_handler(request: Request, exc: RateLimitExceeded):
    return Response("rate limit exceeded", status_code=429)
app.add_middleware(
    CORSMiddleware,
    # Temporary development setting for Flutter Web's changing local port.
    # Restrict this to known frontend origins before production deployment.
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)

@app.middleware("http")
async def security_middleware(request: Request, call_next):
    request_id = request.headers.get("x-request-id") or str(uuid4())
    content_length = request.headers.get("content-length", "0")
    if not content_length.isdigit():
        return Response("invalid content-length", status_code=400, headers={"X-Request-ID": request_id})
    if int(content_length) > 1_048_576:
        logger.warning(
            "http_request_rejected method=%s path=%s status=413 request_id=%s",
            request.method,
            request.url.path,
            request_id,
        )
        return Response("request too large", status_code=413, headers={"X-Request-ID": request_id})
    started_at = perf_counter()
    try:
        response = await call_next(request)
    except Exception:
        logger.exception(
            "http_request_failed method=%s path=%s request_id=%s",
            request.method,
            request.url.path,
            request_id,
        )
        raise
    response.headers["X-Request-ID"] = request_id
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    # D5: API responses carry tokens and personal data; endpoints may override.
    response.headers.setdefault("Cache-Control", "no-store")
    logger.info(
        "http_request method=%s path=%s status=%s duration_ms=%.1f request_id=%s",
        request.method,
        request.url.path,
        response.status_code,
        (perf_counter() - started_at) * 1000,
        request_id,
    )
    return response

from .api.v1 import router as v1_router

app.include_router(v1_router)
