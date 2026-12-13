from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models.enums import FamilyRole


class FamilyCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    currency_code: str = Field(default="IDR", min_length=3, max_length=3)
    owner_display_name: str = Field(min_length=1, max_length=120)

    @field_validator("name", "owner_display_name")
    @classmethod
    def strip_text(cls, value: str) -> str:
        stripped = value.strip()
        if not stripped:
            raise ValueError("Value must not be blank.")
        return stripped

    @field_validator("currency_code")
    @classmethod
    def normalize_currency_code(cls, value: str) -> str:
        normalized = value.strip().upper()
        if len(normalized) != 3 or not normalized.isalpha():
            raise ValueError("currency_code must be a 3-letter ISO code.")
        return normalized


class FamilyUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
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
    def normalize_currency_code(cls, value: str | None) -> str | None:
        if value is None:
            return None
        normalized = value.strip().upper()
        if len(normalized) != 3 or not normalized.isalpha():
            raise ValueError("currency_code must be a 3-letter ISO code.")
        return normalized


class FamilyRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    name: str
    currency_code: str
    created_at: datetime
    updated_at: datetime


class FamilyMemberCreate(BaseModel):
    display_name: str = Field(min_length=1, max_length=120)
    role: FamilyRole = FamilyRole.PARENT
    user_id: UUID | None = None

    @field_validator("display_name")
    @classmethod
    def strip_display_name(cls, value: str) -> str:
        stripped = value.strip()
        if not stripped:
            raise ValueError("display_name must not be blank.")
        return stripped


class FamilyMemberUpdate(BaseModel):
    display_name: str | None = Field(default=None, min_length=1, max_length=120)
    role: FamilyRole | None = None

    @field_validator("display_name")
    @classmethod
    def strip_display_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        stripped = value.strip()
        if not stripped:
            raise ValueError("display_name must not be blank.")
        return stripped


class FamilyMemberRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    user_id: UUID | None
    display_name: str
    role: FamilyRole
    is_archived: bool
    joined_at: datetime
    created_at: datetime
    updated_at: datetime
