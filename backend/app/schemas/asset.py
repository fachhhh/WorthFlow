from datetime import datetime
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models.enums import AssetType


class AssetCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    asset_type: AssetType
    owner_member_id: UUID | None = None
    institution: str | None = Field(default=None, max_length=120)
    account_number_last4: str | None = Field(default=None, max_length=4)
    initial_balance: Decimal = Field(
        default=Decimal("0.00"),
        ge=0,
        max_digits=18,
        decimal_places=2,
    )
    current_balance: Decimal | None = Field(
        default=None,
        ge=0,
        max_digits=18,
        decimal_places=2,
    )
    currency_code: str = Field(default="IDR", min_length=3, max_length=3)

    @field_validator("name")
    @classmethod
    def strip_name(cls, value: str) -> str:
        stripped = value.strip()
        if not stripped:
            raise ValueError("name must not be blank.")
        return stripped

    @field_validator("institution", "account_number_last4")
    @classmethod
    def normalize_optional(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        return stripped or None

    @field_validator("currency_code")
    @classmethod
    def normalize_currency(cls, value: str) -> str:
        normalized = value.strip().upper()
        if len(normalized) != 3 or not normalized.isalpha():
            raise ValueError("currency_code must be a 3-letter ISO code.")
        return normalized


class AssetUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    asset_type: AssetType | None = None
    owner_member_id: UUID | None = None
    institution: str | None = Field(default=None, max_length=120)
    account_number_last4: str | None = Field(default=None, max_length=4)
    current_balance: Decimal | None = Field(
        default=None,
        ge=0,
        max_digits=18,
        decimal_places=2,
    )
    currency_code: str | None = Field(default=None, min_length=3, max_length=3)

    @field_validator("name")
    @classmethod
    def strip_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        if not stripped:
            raise ValueError("name must not be blank.")
        return stripped

    @field_validator("currency_code")
    @classmethod
    def normalize_currency(cls, value: str | None) -> str | None:
        if value is None:
            return None
        normalized = value.strip().upper()
        if len(normalized) != 3 or not normalized.isalpha():
            raise ValueError("currency_code must be a 3-letter ISO code.")
        return normalized


class AssetRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    owner_member_id: UUID | None
    name: str
    asset_type: AssetType
    institution: str | None
    account_number_last4: str | None
    initial_balance: Decimal
    current_balance: Decimal
    currency_code: str
    is_archived: bool
    created_at: datetime
    updated_at: datetime


class AssetValuationCreate(BaseModel):
    valuation_amount: Decimal = Field(ge=0, max_digits=18, decimal_places=2)
    valuation_date: datetime
    notes: str | None = Field(default=None, max_length=2000)

    @field_validator("notes")
    @classmethod
    def normalize_notes(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        return stripped or None


class AssetValuationRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    asset_id: UUID
    valuation_amount: Decimal
    valuation_date: datetime
    notes: str | None
    created_at: datetime


class AssetSummaryRead(BaseModel):
    total_assets: Decimal
    total_liabilities: Decimal
    net_worth: Decimal
    asset_count: int
    by_type: dict[str, Decimal]
