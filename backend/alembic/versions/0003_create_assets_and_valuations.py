"""create assets and asset_valuations tables

Revision ID: 0003_assets_valuations
Revises: 0002_core_tx_audit
Create Date: 2026-12-13 10:03:00

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0003_assets_valuations"
down_revision: str | None = "0002_core_tx_audit"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "assets",
        sa.Column("id", sa.Uuid(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "family_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("families.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "owner_member_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("family_members.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column(
            "asset_type",
            sa.Enum(
                "cash",
                "bank",
                "ewallet",
                "gold",
                "crypto",
                "stock",
                "property",
                "loan",
                name="assettype",
                native_enum=False,
                length=32,
            ),
            nullable=False,
        ),
        sa.Column("institution", sa.String(length=120), nullable=True),
        sa.Column("account_number_last4", sa.String(length=4), nullable=True),
        sa.Column(
            "initial_balance",
            sa.Numeric(precision=18, scale=2),
            nullable=False,
            server_default="0.00",
        ),
        sa.Column(
            "current_balance",
            sa.Numeric(precision=18, scale=2),
            nullable=False,
            server_default="0.00",
        ),
        sa.Column(
            "currency_code",
            sa.String(length=3),
            nullable=False,
            server_default="IDR",
        ),
        sa.Column(
            "is_archived",
            sa.Boolean(),
            nullable=False,
            server_default=sa.false(),
        ),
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
    op.create_index("ix_assets_family_id", "assets", ["family_id"])
    op.create_index("ix_assets_owner_member_id", "assets", ["owner_member_id"])
    op.create_index("ix_assets_asset_type", "assets", ["asset_type"])

    op.create_table(
        "asset_valuations",
        sa.Column("id", sa.Uuid(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "asset_id",
            sa.Uuid(as_uuid=True),
            sa.ForeignKey("assets.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "valuation_amount",
            sa.Numeric(precision=18, scale=2),
            nullable=False,
        ),
        sa.Column(
            "valuation_date",
            sa.DateTime(timezone=True),
            nullable=False,
        ),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index(
        "ix_asset_valuations_asset_id",
        "asset_valuations",
        ["asset_id"],
    )
    op.create_index(
        "ix_asset_valuations_valuation_date",
        "asset_valuations",
        ["valuation_date"],
    )


def downgrade() -> None:
    op.drop_index("ix_asset_valuations_valuation_date", table_name="asset_valuations")
    op.drop_index("ix_asset_valuations_asset_id", table_name="asset_valuations")
    op.drop_table("asset_valuations")

    op.drop_index("ix_assets_asset_type", table_name="assets")
    op.drop_index("ix_assets_owner_member_id", table_name="assets")
    op.drop_index("ix_assets_family_id", table_name="assets")
    op.drop_table("assets")
