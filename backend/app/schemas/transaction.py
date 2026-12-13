from datetime import datetime
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models.enums import TransactionSource, TransactionType


class TransactionCreate(BaseModel):
    category_id: UUID
    transaction_type: TransactionType | None = None
    source: TransactionSource = TransactionSource.MANUAL
    amount: Decimal = Field(gt=0, max_digits=18, decimal_places=2)
    transaction_date: datetime
    source_asset_id: UUID | None = None
    destination_asset_id: UUID | None = None
    merchant: str | None = Field(default=None, max_length=160)
    description: str | None = Field(default=None, max_length=2000)
    attachment_url: str | None = Field(default=None, max_length=500)

    @field_validator("merchant", "description", "attachment_url")
    @classmethod
    def normalize_optional_text(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        return stripped or None


class TransactionUpdate(BaseModel):
    category_id: UUID | None = None
    transaction_type: TransactionType | None = None
    amount: Decimal | None = Field(
        default=None,
        gt=0,
        max_digits=18,
        decimal_places=2,
    )
    transaction_date: datetime | None = None
    source_asset_id: UUID | None = None
    destination_asset_id: UUID | None = None
    merchant: str | None = Field(default=None, max_length=160)
    description: str | None = Field(default=None, max_length=2000)
    attachment_url: str | None = Field(default=None, max_length=500)

    @field_validator("merchant", "description", "attachment_url")
    @classmethod
    def normalize_optional_text(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        return stripped or None


class TransactionRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    member_id: UUID
    category_id: UUID
    source_asset_id: UUID | None
    destination_asset_id: UUID | None
    transaction_type: TransactionType
    source: TransactionSource
    amount: Decimal
    transaction_date: datetime
    merchant: str | None
    description: str | None
    attachment_url: str | None
    is_archived: bool
    created_at: datetime
    updated_at: datetime
