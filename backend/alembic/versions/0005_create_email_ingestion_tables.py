"""create email_accounts and email_messages tables

Revision ID: 0005_email_ingestion
Revises: 0004_ocr_and_drafts
Create Date: 2026-12-13 10:58:00

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0005_email_ingestion"
down_revision: str | None = "0004_ocr_and_drafts"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "email_accounts",
        sa.Column("id", sa.Uuid(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "family_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("families.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "member_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("family_members.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("email_address", sa.String(length=255), nullable=False),
        sa.Column(
            "provider",
            sa.String(length=32),
            nullable=False,
            server_default="gmail",
        ),
        sa.Column(
            "is_active",
            sa.Boolean(),
            nullable=False,
            server_default=sa.true(),
        ),
        sa.Column("last_sync_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index("ix_email_accounts_family_id", "email_accounts", ["family_id"])
    op.create_index("ix_email_accounts_member_id", "email_accounts", ["member_id"])

    op.create_table(
        "email_messages",
        sa.Column("id", sa.Uuid(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "email_account_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("email_accounts.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("provider_message_id", sa.String(length=255), nullable=False),
        sa.Column("sender", sa.String(length=255), nullable=False),
        sa.Column("subject", sa.String(length=255), nullable=False),
        sa.Column("snippet", sa.Text(), nullable=True),
        sa.Column("received_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "processing_status",
            sa.String(length=32),
            nullable=False,
            server_default="parsed",
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index(
        "ix_email_messages_email_account_id",
        "email_messages",
        ["email_account_id"],
    )
    op.create_index(
        "ix_email_messages_provider_message_id",
        "email_messages",
        ["provider_message_id"],
        unique=True,
    )
    op.create_index(
        "ix_email_messages_received_at",
        "email_messages",
        ["received_at"],
    )


def downgrade() -> None:
    op.drop_index("ix_email_messages_received_at", table_name="email_messages")
    op.drop_index(
        "ix_email_messages_provider_message_id",
        table_name="email_messages",
    )
    op.drop_index(
        "ix_email_messages_email_account_id",
        table_name="email_messages",
    )
    op.drop_table("email_messages")

    op.drop_index("ix_email_accounts_member_id", table_name="email_accounts")
    op.drop_index("ix_email_accounts_family_id", table_name="email_accounts")
    op.drop_table("email_accounts")
