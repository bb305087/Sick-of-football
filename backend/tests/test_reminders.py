import asyncio
from datetime import datetime, timezone
from types import SimpleNamespace

from app import jobs


class FakeDb:
    def __init__(self, tokens):
        self.tokens, self.executed, self.commits = tokens, 0, 0

    async def scalars(self, _query):
        return SimpleNamespace(all=lambda: self.tokens)

    async def execute(self, _query):
        self.executed += 1

    async def commit(self):
        self.commits += 1


def test_reminders_are_sent_once_and_dead_tokens_removed(monkeypatch) -> None:
    event = SimpleNamespace(club_id=1, title="Mecz", location="Boisko", reminder_sent_at=None,
                            starts_at=datetime(2026, 12, 20, 18, 0, tzinfo=timezone.utc))

    async def due(_db, within_hours=24):
        return [event]

    monkeypatch.setattr(jobs, "upcoming_event_reminders", due)
    calls = []

    async def send(token, title, body):
        calls.append((token, title, body))
        return token != "dead"

    db = FakeDb(["ok", "dead"])
    assert asyncio.run(jobs.send_event_reminders(db, send)) == 1
    assert [c[0] for c in calls] == ["ok", "dead"]
    assert calls[0][1:] == ("Mecz", "20.12 18:00 UTC, Boisko")
    assert db.executed == 1  # usunięty tylko nieważny token
    assert event.reminder_sent_at is not None and db.commits == 1
