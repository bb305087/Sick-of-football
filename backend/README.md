# PostgreSQL backend

FastAPI backend for the Sick of Football Flutter application. Persistence is
PostgreSQL 16 through SQLAlchemy 2 async and asyncpg. Alembic owns the schema;
the application never falls back to in-memory persistence.

## Requirements

- Docker Desktop with Docker Compose
- Python 3.12+ only when running the API outside Docker

## Run API and PostgreSQL in Docker

From the repository root, create the local environment file:

```powershell
cd backend
.\scripts\ensure-local-env.ps1
```

You can run `.\scripts\ensure-local-env.ps1` again after pulling changes. It
creates `.env` when needed and appends the local HTTPS settings if they are
missing:

```env
HTTPS_ENABLED=true
HTTPS_AUTO_GENERATE_DEV_CERT=true
```

Generate the two application secrets:

```powershell
python -c "import secrets; print(secrets.token_urlsafe(48))"
python -c "import secrets,base64,json; print(json.dumps({'1': base64.b64encode(secrets.token_bytes(32)).decode()}))"
```

Put the first result in `SICK_OF_FOOTBALL_JWT_SECRET` and the second in
`SICK_OF_FOOTBALL_DATA_ENCRYPTION_KEYS` in `.env`. Keep `.env` local; never
commit it.

`SICK_OF_FOOTBALL_DATA_ENCRYPTION_KEYS` must be a JSON object, not the raw
Base64 value. If `.env` already contains a raw Base64 key, convert it in
PowerShell without printing the secret:

```powershell
$path = ".env"
$lines = Get-Content $path
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -like "SICK_OF_FOOTBALL_DATA_ENCRYPTION_KEYS=*") {
    $raw = $lines[$i].Split("=", 2)[1]
    $lines[$i] = "SICK_OF_FOOTBALL_DATA_ENCRYPTION_KEYS={`"1`":`"$raw`"}"
  }
}
Set-Content $path $lines
```

Start the database and API:

```powershell
docker compose up --build -d
docker compose ps
docker compose logs -f api
```

For local development the API is available at `http://127.0.0.1:8000`. Check
the database-backed health endpoint and open Swagger UI:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/v1/health
Start-Process http://127.0.0.1:8000/docs
```

### HTTPS deployment

For a deployed instance, place a CA-issued certificate and its private key in
`backend/certs/fullchain.pem` and `backend/certs/privkey.pem` (do not commit
them), then set `HTTPS_ENABLED=true` in `.env` and restart the API. Compose
will serve the API on `https://<host>:8443`; configure the Flutter client with
`--dart-define=API_BASE_URL=https://<host>:8443`. The private key must be
readable only by the deployment user. For production, terminate HTTPS at a
managed reverse proxy/load balancer when available and keep the API port
private.

The development `.env.example` enables both `HTTPS_ENABLED` and
`HTTPS_AUTO_GENERATE_DEV_CERT` by default. After copying it to `.env`, the
first `docker compose up --build` creates a self-signed certificate in the
ignored `backend/certs` directory. Other developers therefore do not need to
exchange certificate files. For the Android emulator, run Flutter with:

```powershell
flutter run --dart-define=API_BASE_URL=https://10.0.2.2:8443 `
  --dart-define=ALLOW_SELF_SIGNED_CERTS=true
```

`ALLOW_SELF_SIGNED_CERTS` works only in debug builds and only for local
hosts on port 8443. A self-signed certificate must never be accepted this way
in a production deployment; use a CA-issued certificate there.

## Push notifications (FCM)

Push is off unless the Firebase app config is passed at build time (values
from Firebase console → Project settings → your Android app):

```powershell
flutter run --dart-define=API_BASE_URL=... `
  --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... `
  --dart-define=FIREBASE_SENDER_ID=... --dart-define=FIREBASE_PROJECT_ID=...
```

After login the app asks for notification permission and registers its FCM
token via `POST /api/v1/devices`; logout removes it with
`DELETE /api/v1/devices/{token}`.

Sending: set `FCM_SERVICE_ACCOUNT_FILE` to a Firebase service-account JSON
(mount it into the container; never commit it), apply the migration
(`alembic upgrade head`) and run the one-shot job from cron or any scheduler,
e.g. every 15 minutes:

```sh
docker compose exec api sh -c "PYTHONPATH=/app python scripts/send_reminders.py"
```

Each event gets one reminder (24 h before the start) to every device in the
club; tokens rejected by FCM as unregistered are deleted. Notification text
contains only the event title, time and location.

## Physical Android phone over USB

For a physical Android phone connected by USB, enable **USB debugging** and
accept the debugging prompt on the phone. Then, from the repository root,
forward the backend port through ADB:

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb devices
& $adb reverse tcp:8000 tcp:8000
& $adb reverse --list
```

Run the Flutter app on the physical device with the USB endpoint:

```powershell
flutter run -d <device-id> --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Get `<device-id>` from `flutter devices` (for example, `R3CTC00HY3P`).
`adb reverse` must be repeated after reconnecting or restarting the phone.
This method keeps the backend on the computer and does not expose port 8000
to the local network. The `10.0.2.2` address remains the default for an
Android emulator.

The API container runs Alembic as `sof_migrator`, then runs the demo seed and
the application as the restricted `sof_app` user. User passwords are hashed
with Argon2id before being written to PostgreSQL; refresh tokens are stored
only as SHA-256 digests. The focused check is
`python -m pytest -q tests/test_security.py`.

The API records request method, path, status, duration, and request ID only.
It does not log request bodies, query strings, authorization headers, tokens,
passwords, or medical data. Docker retains at most five 10 MB API log files;
configure the production log collector with an equivalent or stricter
retention policy.

Stop containers while preserving data:

```powershell
docker compose down
```

Remove containers and the local PostgreSQL volume (deletes all local data):

```powershell
docker compose down -v
```

## Tests

Run the API tests against the PostgreSQL service:

```powershell
docker compose exec api pytest -q
```

## Run FastAPI on the host

Docker can run only PostgreSQL while FastAPI runs from a Python virtual
environment:

```powershell
cd backend
docker compose up -d db
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
```

Change `DATABASE_URL` in `.env` from the Compose hostname `db` to `localhost`,
then run:

```powershell
alembic upgrade head
python scripts/seed.py
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

## Demo accounts

| Email | Password | Role |
| --- | --- | --- |
| `admin` | `admin` | coach |
| `player@example.com` | `password123` | player |

The development seed also creates ten additional players, for eleven demo
players in total. They all use the password `password123` and are assigned
positions so they can be used in tactic lineups. The seed is idempotent and
runs automatically when the API container starts.

## API

Documentation: `http://127.0.0.1:8000/docs`

Main endpoints include:

- `GET /api/v1/health`
- `POST /api/v1/auth/login`, `/auth/refresh`, `/auth/logout`, `/auth/change-password`
- `POST /api/v1/auth/register-coach`, `/auth/register-player`
- `GET|PATCH /api/v1/users/me`, `GET|PUT /api/v1/users/me/photo`
- `GET /api/v1/events`, `POST /api/v1/events` (coach only),
  `PUT /api/v1/events/{event_id}/availability`
- `GET /api/v1/club/members`, `DELETE /api/v1/club/members/{member_id}` (coach only)
- `GET /api/v1/tactics`, `POST|PUT|DELETE /api/v1/tactics` (coach only)
- `GET|POST /api/v1/medical-reports`, `DELETE /api/v1/medical-reports/{report_id}` (coach only)
- `GET /api/v1/medical-reports/absences` (coach only, decrypted absence reasons)

Chronione endpointy wymagaja naglowka `Authorization` z tokenem dostepowym
w schemacie Bearer. Aplikacja ma jedna wersje API: `/api/v1`.
