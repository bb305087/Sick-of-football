"""Authorization matrix (docs/arkusze/zajecia_8/raport-api.md, 1.2) and session
scenarios (docs/arkusze/zajecia_6/raport-sesje.md, 1.2) with two clubs A and B."""
import os
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone
from uuid import uuid4

import pytest

if not os.getenv("DATABASE_URL"):
    pytest.skip("PostgreSQL integration tests require DATABASE_URL", allow_module_level=True)

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
PASSWORD = "Secure-Orange-47!"


def bearer(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def login_v1(email: str, password: str = PASSWORD) -> dict:
    response = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert response.status_code == 200, response.text
    return response.json()


def new_club() -> dict:
    """Coach + player of a fresh club, plus one event and one unpublished tactic."""
    coach_email = f"coach-{uuid4().hex}@example.com"
    assert client.post("/api/v1/auth/register-coach", json={
        "email": coach_email, "password": PASSWORD,
        "full_name": "Coach", "club_name": f"Club {uuid4().hex[:6]}",
    }).status_code == 201
    coach = login_v1(coach_email)["access_token"]
    invite = client.post("/api/v1/club/invitations", headers=bearer(coach),
                         json={"expires_in_hours": 24, "max_uses": 1}).json()["token"]
    player_email = f"player-{uuid4().hex}@example.com"
    assert client.post("/api/v1/auth/register-player", json={
        "email": player_email, "password": PASSWORD,
        "full_name": "Player", "invite_token": invite,
    }).status_code == 201
    player_tokens = login_v1(player_email)
    starts = datetime.now(timezone.utc) + timedelta(days=3)
    event = client.post("/api/v1/events", headers=bearer(coach), json={
        "type": "training", "title": "Trening",
        "starts_at": starts.isoformat(), "ends_at": (starts + timedelta(hours=2)).isoformat(),
    })
    assert event.status_code == 201, event.text
    tactic = client.post("/api/v1/tactics", headers=bearer(coach), json={
        "title": "Ukryta", "lineup": [], "published": False,
    })
    assert tactic.status_code == 201, tactic.text
    invitations = client.get("/api/v1/club/invitations", headers=bearer(coach)).json()
    return {
        "coach": coach, "player": player_tokens["access_token"],
        "player_refresh": player_tokens["refresh_token"], "player_email": player_email,
        "event_id": event.json()["id"], "tactic_id": tactic.json()["id"],
        "invitation_id": invitations[0]["id"] if invitations else str(uuid4()),
    }


@pytest.fixture(scope="module")
def clubs() -> tuple[dict, dict]:
    return new_club(), new_club()


PROTECTED = [
    ("GET", "/api/auth/me"), ("GET", "/api/events"), ("GET", "/api/tactics"),
    ("GET", "/api/team/members"), ("GET", "/api/medical-reports"),
    ("GET", "/api/profile/photo"), ("GET", "/api/v1/users/me"),
    ("GET", "/api/v1/club"), ("GET", "/api/v1/events"), ("GET", "/api/v1/tactics"),
    ("GET", "/api/v1/medical-reports"), ("POST", "/api/v1/auth/logout-all"),
]


@pytest.mark.parametrize(("method", "path"), PROTECTED)
def test_no_token_is_rejected(method: str, path: str) -> None:
    assert client.request(method, path).status_code == 401


def test_tampered_and_unsigned_tokens_are_rejected(clubs) -> None:
    a, _ = clubs
    header, payload, signature = a["player"].split(".")
    forged_sig = header + "." + payload + "." + ("A" if signature[0] != "A" else "B") + signature[1:]
    unsigned = "eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0." + payload + "."
    for token in (forged_sig, unsigned, "not-a-jwt"):
        assert client.get("/api/v1/users/me", headers=bearer(token)).status_code == 401


def test_coach_cannot_touch_objects_of_another_club(clubs) -> None:
    a, b = clubs
    h = bearer(a["coach"])
    ev, tac, inv = b["event_id"], b["tactic_id"], b["invitation_id"]
    checks = [
        client.get(f"/api/v1/events/{ev}", headers=h),
        client.patch(f"/api/v1/events/{ev}", headers=h, json={"title": "x"}),
        client.delete(f"/api/v1/events/{ev}", headers=h),
        client.get(f"/api/v1/events/{ev}/availability", headers=h),
        client.get(f"/api/v1/events/{ev}/availability/summary", headers=h),
        client.get(f"/api/v1/tactics/{tac}", headers=h),
        client.put(f"/api/v1/tactics/{tac}", headers=h, json={
            "title": "x", "lineup": [], "published": True,
            "expected_version": 1}),
        client.delete(f"/api/v1/tactics/{tac}", headers=h),
        client.put(f"/api/tactics/{tac}", headers=h, json={"title": "x", "content": "x", "published": True}),
        client.delete(f"/api/tactics/{tac}", headers=h),
        client.delete(f"/api/v1/club/invitations/{inv}", headers=h),
        client.delete(f"/api/invitations/{inv}", headers=h),
        client.post(f"/api/events/{ev}/attendance", headers=h, json={"status": "present"}),
    ]
    assert [r.status_code for r in checks] == [404] * len(checks)
    # Lists never contain club B objects.
    ids = {e["id"] for e in client.get("/api/v1/events?limit=100", headers=h).json()["items"]}
    assert ev not in ids
    ids = {t["id"] for t in client.get("/api/tactics", headers=h).json()}
    assert tac not in ids


def test_player_gets_403_on_coach_functions(clubs) -> None:
    a, _ = clubs
    h = bearer(a["player"])
    starts = (datetime.now(timezone.utc) + timedelta(days=1)).isoformat()
    checks = [
        client.post("/api/v1/events", headers=h, json={"type": "match", "title": "x", "starts_at": starts}),
        client.post("/api/events", headers=h, json={"type": "match", "title": "x", "starts_at": starts}),
        client.patch(f"/api/v1/events/{a['event_id']}", headers=h, json={"title": "x"}),
        client.delete(f"/api/v1/events/{a['event_id']}", headers=h),
        client.post("/api/v1/tactics", headers=h, json={"title": "x", "lineup": []}),
        client.delete(f"/api/v1/tactics/{a['tactic_id']}", headers=h),
        client.get("/api/v1/medical-reports", headers=h),
        client.get("/api/medical-reports", headers=h),
        client.post("/api/v1/club/invitations", headers=h, json={"expires_in_hours": 1, "max_uses": 1}),
        client.get("/api/invitations", headers=h),
        client.patch("/api/v1/club", headers=h, json={"name": "przejęty"}),
        client.delete(f"/api/team/members/{uuid4()}", headers=h),
        client.get(f"/api/v1/events/{a['event_id']}/availability", headers=h),
    ]
    assert [r.status_code for r in checks] == [403] * len(checks)


def test_player_does_not_see_unpublished_tactic(clubs) -> None:
    a, _ = clubs
    assert client.get(f"/api/v1/tactics/{a['tactic_id']}", headers=bearer(a["player"])).status_code == 404


def test_role_field_cannot_be_mass_assigned(clubs) -> None:
    a, _ = clubs
    h = bearer(a["player"])
    assert client.patch("/api/v1/users/me", headers=h,
                        json={"full_name": "P", "role": "coach"}).status_code == 422
    assert client.patch("/api/auth/me", headers=h, json={"role": "coach"}).status_code == 422
    assert client.get("/api/v1/users/me", headers=h).json()["role"] == "player"


def test_responses_do_not_leak_extra_fields(clubs) -> None:
    a, _ = clubs
    me = client.get("/api/auth/me", headers=bearer(a["player"])).json()
    assert "password_hash" not in me
    # API3: players do not need other members' e-mail addresses.
    for path in ("/api/team/members", "/api/v1/club/members"):
        body = client.get(path, headers=bearer(a["player"])).json()
        members = body["items"] if isinstance(body, dict) else body
        assert members and all("email" not in m for m in members), path
    coach_view = client.get("/api/team/members", headers=bearer(a["coach"])).json()
    assert all("email" in m for m in coach_view)


@pytest.mark.parametrize("path", ["/api/auth/login", "/api/v1/auth/login"])
def test_login_is_rate_limited(path: str) -> None:
    statuses = [client.post(path, json={"email": f"nobody-{uuid4().hex}@example.com",
                                        "password": "wrong"}).status_code for _ in range(12)]
    assert 429 in statuses


def test_locked_account_is_indistinguishable_from_unknown_account(clubs) -> None:
    email = f"lock-{uuid4().hex}@example.com"
    assert client.post("/api/v1/auth/register-coach", json={
        "email": email, "password": PASSWORD, "full_name": "L", "club_name": "L"}).status_code == 201
    for _ in range(5):
        client.post("/api/auth/login", json={"email": email, "password": "wrong"})
    locked = client.post("/api/auth/login", json={"email": email, "password": PASSWORD})
    unknown = client.post("/api/auth/login", json={"email": f"x-{email}", "password": PASSWORD})
    assert locked.status_code == unknown.status_code == 401
    assert locked.json() == unknown.json()


@pytest.mark.parametrize("path", ["/api/v1/events", "/api/v1/tactics", "/api/v1/medical-reports"])
def test_pagination_is_bounded(clubs, path: str) -> None:
    a, _ = clubs
    h = bearer(a["coach"])
    assert client.get(f"{path}?limit=100000", headers=h).status_code == 422
    assert client.get(f"{path}?offset=-1", headers=h).status_code == 422


def test_error_responses_do_not_expose_internals() -> None:
    response = client.post("/api/v1/auth/login", content=b"{not json", headers={"Content-Type": "application/json"})
    assert response.status_code == 422
    assert "Traceback" not in response.text and "sqlalchemy" not in response.text.lower()
    bad_length = client.get("/api/v1/health", headers={"Content-Length": "abc"})
    assert bad_length.status_code in (200, 400)


def test_api_responses_are_not_cacheable(clubs) -> None:
    a, _ = clubs
    response = client.get("/api/auth/me", headers=bearer(a["player"]))
    assert response.headers["Cache-Control"] == "no-store"


def test_coach_sees_members_without_response_in_availability_list(clubs) -> None:
    a, _ = clubs
    body = client.get(f"/api/v1/events/{a['event_id']}/availability", headers=bearer(a["coach"])).json()
    assert {item["status"] for item in body["items"]} == {"no_response"}
    assert len(body["items"]) == 2
    summary = client.get(f"/api/v1/events/{a['event_id']}/availability/summary", headers=bearer(a["player"]))
    assert summary.json() == {"present": 0, "absent": 0, "no_response": 2}


def test_refresh_token_reuse_revokes_whole_family() -> None:
    club = new_club()
    first = client.post("/api/v1/auth/refresh", json={"refresh_token": club["player_refresh"]})
    assert first.status_code == 200
    successor = first.json()["refresh_token"]
    reuse = client.post("/api/v1/auth/refresh", json={"refresh_token": club["player_refresh"]})
    assert reuse.status_code == 401
    # Reuse of a rotated token kills its successor as well (stolen-token detection).
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": successor}).status_code == 401


def test_logout_revokes_refresh_token() -> None:
    club = new_club()
    assert client.post("/api/auth/logout", json={"refresh_token": club["player_refresh"]}).status_code == 204
    assert client.post("/api/auth/refresh", json={"refresh_token": club["player_refresh"]}).status_code == 401


def test_password_change_ends_other_sessions() -> None:
    club = new_club()
    other_session = login_v1(club["player_email"])
    time.sleep(1.1)  # tokens_valid_after has 1 s resolution (JWT iat is an integer)
    changed = client.post("/api/auth/password", headers=bearer(club["player"]), json={
        "current_password": PASSWORD, "new_password": "Another-Purple-93!"})
    assert changed.status_code == 204
    assert client.get("/api/v1/users/me", headers=bearer(other_session["access_token"])).status_code == 401
    assert client.post("/api/v1/auth/refresh",
                       json={"refresh_token": other_session["refresh_token"]}).status_code == 401
    assert client.post("/api/v1/auth/login",
                       json={"email": club["player_email"], "password": PASSWORD}).status_code == 401


def test_logout_all_ends_every_session() -> None:
    club = new_club()
    time.sleep(1.1)
    assert client.post("/api/v1/auth/logout-all", headers=bearer(club["player"])).status_code == 204
    assert client.get("/api/v1/users/me", headers=bearer(club["player"])).status_code == 401
    assert client.post("/api/v1/auth/refresh",
                       json={"refresh_token": club["player_refresh"]}).status_code == 401


def test_swagger_is_disabled_in_production() -> None:
    code = "from app.main import app; print(app.docs_url, app.redoc_url, app.openapi_url)"
    out = subprocess.run([sys.executable, "-c", code], env={**os.environ, "ENV": "prod"},
                         capture_output=True, text=True, check=True).stdout.split()
    assert out == ["None", "None", "None"]
