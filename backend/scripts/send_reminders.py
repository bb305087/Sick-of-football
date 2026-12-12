"""Jednorazowe zadanie dla crona/schedulera: PYTHONPATH=/app python scripts/send_reminders.py"""
import asyncio
from app.core.config import get_settings
from app.db.session import session_factory
from app.jobs import send_event_reminders
from app.push import FcmClient

async def main() -> None:
    path = get_settings().fcm_service_account_file
    if not path:
        print("FCM_SERVICE_ACCOUNT_FILE not set; reminders skipped")
        return
    fcm = FcmClient(path)
    try:
        async with session_factory()() as db:
            print(f"sent {await send_event_reminders(db, fcm.send)} reminders")
    finally:
        await fcm.aclose()

if __name__ == "__main__":
    asyncio.run(main())
