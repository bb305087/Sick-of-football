"""Small, idempotent maintenance jobs, suitable for a scheduler or a one-shot worker."""
from collections.abc import Awaitable, Callable
from datetime import datetime, timedelta, timezone
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession
from app.models import RefreshToken, Event, DeviceToken, User

async def cleanup_refresh_tokens(db: AsyncSession) -> int:
    result = await db.execute(delete(RefreshToken).where(
        RefreshToken.expires_at < datetime.now(timezone.utc)))
    await db.commit()
    return result.rowcount or 0

async def upcoming_event_reminders(db: AsyncSession, *, within_hours: int = 24) -> list[Event]:
    now = datetime.now(timezone.utc)
    return list((await db.scalars(select(Event).where(
        Event.starts_at >= now, Event.starts_at <= now + timedelta(hours=within_hours),
        Event.reminder_sent_at.is_(None)))).all())

async def send_event_reminders(
    db: AsyncSession, send: Callable[[str, str, str], Awaitable[bool]], *, within_hours: int = 24,
) -> int:
    """Wysyła przypomnienia o nadchodzących wydarzeniach; zwraca liczbę wysłanych powiadomień.

    `send(token, title, body)` zwraca False dla nieważnego tokenu (zostaje usunięty).
    Błąd wysyłki przerywa zadanie przed oznaczeniem wydarzenia, więc kolejny przebieg ponowi próbę
    (shortcut: ponowienie może zdublować powiadomienie dla tokenów, które już dostały wiadomość).
    """
    sent = 0
    for event in await upcoming_event_reminders(db, within_hours=within_hours):
        tokens = list((await db.scalars(select(DeviceToken.fcm_token).join(
            User, User.id == DeviceToken.user_id).where(User.club_id == event.club_id))).all())
        # Treść bez danych wrażliwych: tytuł i godzina wydarzenia (widoczne na ekranie blokady).
        body = f"{event.starts_at:%d.%m %H:%M} UTC" + (f", {event.location}" if event.location else "")
        for token in tokens:
            if await send(token, event.title, body):
                sent += 1
            else:
                await db.execute(delete(DeviceToken).where(DeviceToken.fcm_token == token))
        event.reminder_sent_at = datetime.now(timezone.utc)
        await db.commit()
    return sent
