"""Wysyłka FCM (HTTP v1) przez httpx + PyJWT, bez firebase-admin."""
import json
import time

import httpx
import jwt

_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"


class FcmClient:
    def __init__(self, service_account_file: str) -> None:
        with open(service_account_file, encoding="utf-8") as f:
            self._account = json.load(f)
        self._http = httpx.AsyncClient(timeout=10)
        self._access_token = ""
        self._expires = 0.0

    async def _token(self) -> str:
        if time.time() < self._expires - 60:
            return self._access_token
        now = int(time.time())
        assertion = jwt.encode(
            {"iss": self._account["client_email"], "scope": _SCOPE,
             "aud": self._account["token_uri"], "iat": now, "exp": now + 3600},
            self._account["private_key"], algorithm="RS256")
        r = await self._http.post(self._account["token_uri"], data={
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": assertion})
        r.raise_for_status()
        self._access_token = r.json()["access_token"]
        self._expires = time.time() + r.json().get("expires_in", 3600)
        return self._access_token

    async def send(self, fcm_token: str, title: str, body: str) -> bool:
        """True = wysłano; False = token nieważny (do usunięcia). Inne błędy rzucają wyjątek."""
        r = await self._http.post(
            f"https://fcm.googleapis.com/v1/projects/{self._account['project_id']}/messages:send",
            headers={"Authorization": f"Bearer {await self._token()}"},
            json={"message": {"token": fcm_token, "notification": {"title": title, "body": body}}})
        if r.status_code in (400, 404) and any(
                d.get("errorCode") in ("UNREGISTERED", "INVALID_ARGUMENT")
                for d in r.json().get("error", {}).get("details", [])):
            return False
        r.raise_for_status()
        return True

    async def aclose(self) -> None:
        await self._http.aclose()
