"""Track which events already had their push reminder sent."""

import sqlalchemy as sa
from alembic import op

revision = "0007_event_reminder_sent"
down_revision = "0006_merge_profile_heads"


def upgrade() -> None:
    op.add_column("events", sa.Column("reminder_sent_at", sa.DateTime(timezone=True)))


def downgrade() -> None:
    op.drop_column("events", "reminder_sent_at")
