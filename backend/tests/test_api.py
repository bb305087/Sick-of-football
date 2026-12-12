import os
from uuid import uuid4

import pytest

if not os.getenv("DATABASE_URL"):
    pytest.skip("PostgreSQL integration tests require DATABASE_URL", allow_module_level=True)

from fastapi.testclient import TestClient

from app.main import app


client = TestClient(app)


def login(email: str, password: str) -> str:
    response = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": password},
    )
    assert response.status_code == 200
    return response.json()["access_token"]


def test_health_endpoint() -> None:
    response = client.get("/api/v1/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_login_returns_access_token_and_role() -> None:
    response = client.post(
        "/api/v1/auth/login",
        json={"email": "admin", "password": "admin"},
    )

    assert response.status_code == 200
    assert response.json()["user"]["role"] == "coach"
    assert response.json()["token_type"] == "bearer"


def test_coach_registration_login_and_tactic_creation() -> None:
    email = f"coach-{uuid4().hex}@example.com"
    password = "Secure-Orange-47!"

    registration = client.post(
        "/api/v1/auth/register-coach",
        json={
            "email": email,
            "password": password,
            "full_name": "Test Coach",
            "club_name": "Test Club",
        },
    )

    assert registration.status_code == 201
    assert registration.json()["role"] == "coach"

    login_response = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": password},
    )

    assert login_response.status_code == 200
    token = login_response.json()["access_token"]

    tactic = client.post(
        "/api/v1/tactics",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "title": "Test formation",
            "formation": "4-3-3",
            "description": "Test lineup",
            "lineup": [
                {"position": position, "player_id": f"player-{index}"}
                for index, position in enumerate(
                    ["GK", "LB", "CB", "CB", "RB", "CM", "CM", "CM", "LW", "ST", "RW"]
                )
            ] + [
                {"position": "SUB", "player_id": "player-11", "substitute": True}
            ],
        },
    )

    assert tactic.status_code == 201
    assert tactic.json()["lineup"][0]["player_id"] == "player-0"

    listed_tactics = client.get(
        "/api/v1/tactics",
        headers={"Authorization": f"Bearer {token}"},
    )

    assert listed_tactics.status_code == 200
    assert listed_tactics.json()["items"][0]["lineup"][0]["player_id"] == "player-0"
    assert listed_tactics.json()["items"][0]["lineup"][-1] == {
        "position": "SUB",
        "player_id": "player-11",
        "substitute": True,
    }


def test_refresh_token_returns_new_access_token() -> None:
    response = client.post(
        "/api/v1/auth/login",
        json={"email": "admin", "password": "admin"},
    )

    refresh_response = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": response.json()["refresh_token"]},
    )

    assert refresh_response.status_code == 200
    assert refresh_response.json()["token_type"] == "bearer"
    assert refresh_response.json()["access_token"]


def test_player_cannot_read_medical_reports() -> None:
    token = login("player@example.com", "password123")

    response = client.get(
        "/api/v1/medical-reports",
        headers={"Authorization": f"Bearer {token}"},
    )

    assert response.status_code == 403


def test_coach_can_read_medical_reports() -> None:
    token = login("admin", "admin")

    response = client.get(
        "/api/v1/medical-reports",
        headers={"Authorization": f"Bearer {token}"},
    )

    assert response.status_code == 200
    assert response.json()["items"][0]["diagnosis"] == "Kontuzja kolana"


def test_coach_sees_at_least_eleven_seeded_players() -> None:
    token = login("admin", "admin")

    response = client.get(
        "/api/v1/club/members?limit=100",
        headers={"Authorization": f"Bearer {token}"},
    )

    assert response.status_code == 200
    members = response.json()["items"]
    assert all("nationality" in member for member in members)
    players = [member for member in members if member["role"] == "player"]
    assert len(players) >= 11
    assert any(member["full_name"] == "Jan Kowalski" for member in players)


def test_player_sees_only_published_tactics() -> None:
    token = login("player@example.com", "password123")

    response = client.get(
        "/api/v1/tactics",
        headers={"Authorization": f"Bearer {token}"},
    )

    assert response.status_code == 200
    assert all(tactic["is_published"] for tactic in response.json()["items"])


def test_single_api_version_only() -> None:
    paths = {route.path for route in app.routes if hasattr(route, "methods")}
    assert all(path.startswith("/api/v1/") or path in {"/docs", "/redoc", "/openapi.json", "/docs/oauth2-redirect"}
               for path in paths)


def test_client_flows_on_v1() -> None:
    from tests.test_authz_matrix import bearer, login_v1, new_club, PASSWORD

    club = new_club()
    coach, player = bearer(club["coach"]), bearer(club["player"])

    # login returns the user with profile fields; profile update changes only sent fields
    body = login_v1(club["player_email"])
    assert body["user"]["role"] == "player" and body["user"]["nationality"] is None
    me = client.patch("/api/v1/users/me", headers=player, json={
        "nationality": "PL", "date_of_birth": None, "position": "ST", "preferred_foot": "right"})
    assert me.status_code == 200 and me.json()["nationality"] == "PL"
    assert me.json()["full_name"] == "Player"

    # profile photo round trip + validation
    photo = {"content": "aGVsbG8=", "content_type": "image/png"}
    assert client.get("/api/v1/users/me/photo", headers=player).json()["content"] is None
    assert client.put("/api/v1/users/me/photo", headers=player, json=photo).status_code == 200
    assert client.get("/api/v1/users/me/photo", headers=player).json() == photo
    assert client.put("/api/v1/users/me/photo", headers=player,
                      json={**photo, "content_type": "text/html"}).status_code == 422

    # members (nationality visible), availability, medical reports, member removal
    members = client.get("/api/v1/club/members?limit=100", headers=coach).json()["items"]
    player_id = next(m["id"] for m in members if m["role"] == "player")
    assert next(m for m in members if m["id"] == player_id)["nationality"] == "PL"
    availability = client.put(f"/api/v1/events/{club['event_id']}/availability", headers=player,
                              json={"status": "injury_illness", "reason": "kontuzja"})
    assert availability.status_code == 200
    created = client.post("/api/v1/medical-reports", headers=coach, json={
        "player_id": player_id, "diagnosis": "Skręcona kostka"})
    assert created.status_code == 201
    listed = client.get("/api/v1/medical-reports", headers=coach).json()["items"]
    assert [r["diagnosis"] for r in listed] == ["Skręcona kostka"]
    absences = client.get("/api/v1/medical-reports/absences", headers=coach).json()["items"]
    assert absences[0]["reason"] == "kontuzja"
    assert client.delete(f"/api/v1/medical-reports/{created.json()['id']}", headers=coach).status_code == 204
    assert client.delete(f"/api/v1/club/members/{player_id}", headers=coach).status_code == 204
    assert client.get("/api/v1/users/me", headers=player).status_code in (200, 401)
    assert client.post("/api/v1/auth/login", json={
        "email": club["player_email"], "password": PASSWORD}).status_code == 401
