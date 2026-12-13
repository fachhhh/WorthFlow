from datetime import datetime
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models.enums import DraftStatus, OCRJobStatus, TransactionSource
from app.schemas.transaction import TransactionRead


class ReceiptExtractRequest(BaseModel):
    image_url: str = Field(min_length=1, max_length=500)
    raw_text: str | None = Field(default=None, max_length=10000)
    image_base64: str | None = None
    mime_type: str | None = Field(default="image/jpeg", max_length=64)
    suggested_category_id: UUID | None = None

    @field_validator("image_url")
    @classmethod
    def strip_url(cls, value: str) -> str:
        stripped = value.strip()
        if not stripped:
            raise ValueError("image_url must not be blank.")
        return stripped


class ReceiptRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    member_id: UUID
    image_url: str
    upload_status: str
    uploaded_at: datetime
    created_at: datetime


class OCRJobRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    receipt_id: UUID
    status: OCRJobStatus
    raw_text: str | None
    confidence_score: Decimal | None
    error_message: str | None
    started_at: datetime | None
    completed_at: datetime | None
    created_at: datetime


class TransactionDraftRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    member_id: UUID
    source_type: TransactionSource
    source_reference_id: UUID | None
    merchant: str | None
    amount: Decimal
    transaction_date: datetime
    suggested_category_id: UUID | None
    suggested_source_asset_id: UUID | None
    suggested_destination_asset_id: UUID | None
    description: str | None
    status: DraftStatus
    reviewed_by: UUID | None
    reviewed_at: datetime | None
    created_at: datetime
    updated_at: datetime


class ReceiptExtractResponse(BaseModel):
    receipt: ReceiptRead
    job: OCRJobRead
    draft: TransactionDraftRead


class DraftUpdateRequest(BaseModel):
    merchant: str | None = Field(default=None, max_length=160)
    amount: Decimal | None = Field(
        default=None,
        gt=0,
        max_digits=18,
        decimal_places=2,
    )
    transaction_date: datetime | None = None
    suggested_category_id: UUID | None = None
    description: str | None = Field(default=None, max_length=2000)


class DraftApproveRequest(BaseModel):
    category_id: UUID | None = None
    merchant: str | None = Field(default=None, max_length=160)
    amount: Decimal | None = Field(
        default=None,
        gt=0,
        max_digits=18,
        decimal_places=2,
    )
    transaction_date: datetime | None = None
    description: str | None = Field(default=None, max_length=2000)


class DraftApproveResponse(BaseModel):
    draft: TransactionDraftRead
    transaction: TransactionRead
