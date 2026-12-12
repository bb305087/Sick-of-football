"""End-to-end HTTPS checks against a RUNNING backend (docker compose up).

Skipped automatically when nothing listens on the HTTPS port.
Override with E2E_HTTPS_URL / E2E_HTTP_URL / E2E_CERT.
"""
import os
import socket
import ssl
from pathlib import Path
from urllib.parse import urlparse

import httpx
import pytest

HTTPS_URL = os.getenv("E2E_HTTPS_URL", "https://127.0.0.1:8443")
HTTP_URL = os.getenv("E2E_HTTP_URL", "http://127.0.0.1:8000")
CERT = Path(os.getenv("E2E_CERT", Path(__file__).parents[1] / "certs" / "fullchain.pem"))


_CTX = ssl.create_default_context(cafile=str(CERT)) if CERT.exists() else None


def _listening(url: str) -> bool:
    u = urlparse(url)
    try:
        with socket.create_connection((u.hostname, u.port), timeout=1):
            return True
    except OSError:
        return False


pytestmark = pytest.mark.skipif(not _listening(HTTPS_URL), reason="backend HTTPS not running")


def test_health_over_https_with_pinned_dev_cert():
    # Full verification (chain + hostname) against the generated dev cert.
    r = httpx.get(f"{HTTPS_URL}/api/v1/health", verify=_CTX)
    assert r.status_code == 200 and r.json() == {"status": "ok"}


def test_untrusted_cert_is_rejected_by_default():
    # What a release app sees: self-signed cert must NOT be accepted.
    with pytest.raises(httpx.ConnectError):
        httpx.get(f"{HTTPS_URL}/api/v1/health")


def test_plain_http_on_tls_port_does_not_serve_api():
    with pytest.raises(httpx.HTTPError):
        httpx.get(HTTPS_URL.replace("https://", "http://") + "/api/v1/health")


def test_no_plain_http_listener():
    # Docker publishes 8000 so a TCP connect succeeds; the request must still fail.
    with pytest.raises(httpx.HTTPError):
        httpx.get(f"{HTTP_URL}/api/v1/health")


def test_auth_endpoint_reachable_over_https():
    # Bad credentials must yield a clean 4xx from the app, not a TLS/5xx failure.
    r = httpx.post(
        f"{HTTPS_URL}/api/v1/auth/login",
        json={"email": "nobody@example.com", "password": "wrong-Password-1"},
        verify=_CTX,
    )
    assert 400 <= r.status_code < 500
