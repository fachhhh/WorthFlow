"""create receipts, ocr_jobs, and transaction_drafts tables

Revision ID: 0004_ocr_and_drafts
Revises: 0003_assets_valuations
Create Date: 2026-12-13 10:16:00

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0004_ocr_and_drafts"
down_revision: str | None = "0003_assets_valuations"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "receipts",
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
            sa.ForeignKey("family_members.id", ondelete="RESTRICT"),
            nullable=False,
        ),
        sa.Column("image_url", sa.String(length=500), nullable=False),
        sa.Column(
            "upload_status",
            sa.String(length=32),
            nullable=False,
            server_default="uploaded",
        ),
        sa.Column(
            "uploaded_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index("ix_receipts_family_id", "receipts", ["family_id"])
    op.create_index("ix_receipts_member_id", "receipts", ["member_id"])

    op.create_table(
        "ocr_jobs",
        sa.Column("id", sa.Uuid(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "receipt_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("receipts.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "status",
            sa.Enum(
                "queued",
                "processing",
                "completed",
                "failed",
                name="ocrjobstatus",
                native_enum=False,
                length=32,
            ),
            nullable=False,
            server_default="queued",
        ),
        sa.Column("raw_text", sa.Text(), nullable=True),
        sa.Column("confidence_score", sa.Numeric(precision=5, scale=4), nullable=True),
        sa.Column("error_message", sa.Text(), nullable=True),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index("ix_ocr_jobs_receipt_id", "ocr_jobs", ["receipt_id"])

    op.create_table(
        "transaction_drafts",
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
            sa.ForeignKey("family_members.id", ondelete="RESTRICT"),
            nullable=False,
        ),
        sa.Column(
            "source_type",
            sa.Enum(
                "manual",
                "email",
                "ocr",
                name="transactionsource",
                native_enum=False,
                length=32,
            ),
            nullable=False,
            server_default="ocr",
        ),
        sa.Column("source_reference_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("merchant", sa.String(length=160), nullable=True),
        sa.Column(
            "amount",
            sa.Numeric(precision=18, scale=2),
            nullable=False,
            server_default="0.00",
        ),
        sa.Column(
            "transaction_date",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "suggested_category_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("categories.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("suggested_source_asset_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column(
            "suggested_destination_asset_id",
            sa.Uuid(as_uuid=True),
            nullable=True,
        ),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column(
            "status",
            sa.Enum(
                "pending_review",
                "approved",
                "rejected",
                name="draftstatus",
                native_enum=False,
                length=32,
            ),
            nullable=False,
            server_default="pending_review",
        ),
        sa.Column(
            "reviewed_by",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("family_members.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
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
    op.create_index(
        "ix_transaction_drafts_family_id",
        "transaction_drafts",
        ["family_id"],
    )
    op.create_index(
        "ix_transaction_drafts_member_id",
        "transaction_drafts",
        ["member_id"],
    )
    op.create_index(
        "ix_transaction_drafts_source_reference_id",
        "transaction_drafts",
        ["source_reference_id"],
    )
    op.create_index(
        "ix_transaction_drafts_status",
        "transaction_drafts",
        ["status"],
    )


def downgrade() -> None:
    op.drop_index("ix_transaction_drafts_status", table_name="transaction_drafts")
    op.drop_index(
        "ix_transaction_drafts_source_reference_id",
        table_name="transaction_drafts",
    )
    op.drop_index("ix_transaction_drafts_member_id", table_name="transaction_drafts")
    op.drop_index("ix_transaction_drafts_family_id", table_name="transaction_drafts")
    op.drop_table("transaction_drafts")

    op.drop_index("ix_ocr_jobs_receipt_id", table_name="ocr_jobs")
    op.drop_table("ocr_jobs")

    op.drop_index("ix_receipts_member_id", table_name="receipts")
    op.drop_index("ix_receipts_family_id", table_name="receipts")
    op.drop_table("receipts")
