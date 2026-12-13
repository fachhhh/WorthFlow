from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.schemas.ocr import TransactionDraftRead


class EmailAccountCreate(BaseModel):
    email_address: str = Field(min_length=3, max_length=255)
    provider: str = Field(default="gmail", min_length=2, max_length=32)

    @field_validator("email_address")
    @classmethod
    def normalize_email(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if "@" not in cleaned:
            raise ValueError("email_address must be a valid email.")
        return cleaned

    @field_validator("provider")
    @classmethod
    def normalize_provider(cls, value: str) -> str:
        return value.strip().lower()


class EmailAccountRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    member_id: UUID
    email_address: str
    provider: str
    is_active: bool
    last_sync_at: datetime | None
    created_at: datetime
    updated_at: datetime


class IncomingEmailPayload(BaseModel):
    provider_message_id: str = Field(min_length=1, max_length=255)
    sender: str = Field(min_length=1, max_length=255)
    subject: str = Field(min_length=1, max_length=255)
    body: str = Field(min_length=1, max_length=20000)
    received_at: datetime


class EmailSyncRequest(BaseModel):
    email_account_id: UUID
    messages: list[IncomingEmailPayload] = Field(default_factory=list)


class EmailMessageRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    email_account_id: UUID
    provider_message_id: str
    sender: str
    subject: str
    snippet: str | None
    received_at: datetime
    processing_status: str
    created_at: datetime


class EmailSyncResponse(BaseModel):
    email_account_id: UUID
    parsed_count: int
    ignored_count: int
    skipped_duplicates: int
    created_drafts: list[TransactionDraftRead]
