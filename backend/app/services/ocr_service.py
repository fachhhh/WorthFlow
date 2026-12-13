from datetime import UTC, datetime
from uuid import UUID

from fastapi import status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.models.enums import (
    DraftStatus,
    OCRJobStatus,
    TransactionSource,
    TransactionType,
)
from app.models.family_member import FamilyMember
from app.models.ocr_job import OCRJob
from app.models.receipt import Receipt
from app.models.transaction import Transaction
from app.models.transaction_draft import TransactionDraft
from app.repositories.category_repository import CategoryRepository
from app.repositories.ocr_repository import DraftRepository, OCRRepository
from app.repositories.transaction_repository import TransactionRepository
from app.schemas.ocr import (
    DraftApproveRequest,
    DraftUpdateRequest,
    ReceiptExtractRequest,
)
from app.services.audit_log_service import AuditLogService
from app.services.ocr_extractor import ReceiptExtractor


class OCRService:
    def __init__(
        self,
        db: AsyncSession,
        extractor: ReceiptExtractor,
    ) -> None:
        self._db = db
        self._ocr_repo = OCRRepository(db)
        self._draft_repo = DraftRepository(db)
        self._audit = AuditLogService(db)
        self._extractor = extractor

    async def extract_receipt(
        self,
        membership: FamilyMember,
        payload: ReceiptExtractRequest,
    ) -> tuple[Receipt, OCRJob, TransactionDraft]:
        receipt = await self._ocr_repo.create_receipt(
            family_id=membership.family_id,
            member_id=membership.id,
            image_url=payload.image_url,
            commit=False,
        )
        job = await self._ocr_repo.create_job(
            receipt_id=receipt.id,
            status=OCRJobStatus.PROCESSING,
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="ocr_job",
            entity_id=job.id,
            action="OCR_STARTED",
            new_value={"receipt_id": str(receipt.id)},
            commit=False,
        )

        try:
            extracted = await self._extractor.extract(
                raw_text=payload.raw_text,
                image_base64=payload.image_base64,
                mime_type=payload.mime_type,
            )
        except Exception as exc:
            job.status = OCRJobStatus.FAILED
            job.error_message = str(exc)
            job.completed_at = datetime.now(UTC)
            await self._audit.record(
                family_id=membership.family_id,
                member_id=membership.id,
                entity_type="ocr_job",
                entity_id=job.id,
                action="OCR_FAILED",
                new_value={"error": str(exc)},
                commit=False,
            )
            await self._db.commit()
            raise AppException(
                code="OCR_FAILED",
                message=f"Receipt extraction failed: {exc}",
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            ) from exc

        job.status = OCRJobStatus.COMPLETED
        job.raw_text = extracted.raw_text
        job.confidence_score = extracted.confidence_score
        job.completed_at = datetime.now(UTC)

        draft = await self._draft_repo.create(
            family_id=membership.family_id,
            member_id=membership.id,
            source_type=TransactionSource.OCR,
            source_reference_id=receipt.id,
            merchant=extracted.merchant,
            amount=extracted.amount,
            transaction_date=extracted.transaction_date,
            suggested_category_id=payload.suggested_category_id,
            description=extracted.description,
            commit=False,
        )

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="ocr_job",
            entity_id=job.id,
            action="OCR_COMPLETED",
            new_value={
                "draft_id": str(draft.id),
                "confidence_score": str(extracted.confidence_score),
            },
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction_draft",
            entity_id=draft.id,
            action="DRAFT_CREATED",
            new_value={
                "source_type": "ocr",
                "merchant": draft.merchant,
                "amount": str(draft.amount),
            },
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(receipt)
        await self._db.refresh(job)
        await self._db.refresh(draft)
        return receipt, job, draft

    async def get_job(self, membership: FamilyMember, job_id: UUID) -> OCRJob:
        job = await self._ocr_repo.get_job_in_family(
            family_id=membership.family_id,
            job_id=job_id,
        )
        if job is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="OCR job not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return job


class DraftService:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db
        self._draft_repo = DraftRepository(db)
        self._category_repo = CategoryRepository(db)
        self._tx_repo = TransactionRepository(db)
        self._audit = AuditLogService(db)

    async def list_drafts(
        self,
        membership: FamilyMember,
        status_filter: DraftStatus | None = None,
        source_type: TransactionSource | None = None,
    ) -> list[TransactionDraft]:
        return await self._draft_repo.list_in_family(
            family_id=membership.family_id,
            status=status_filter,
            source_type=source_type,
        )

    async def get_draft(
        self,
        membership: FamilyMember,
        draft_id: UUID,
    ) -> TransactionDraft:
        draft = await self._draft_repo.get_in_family(
            family_id=membership.family_id,
            draft_id=draft_id,
        )
        if draft is None:
            raise AppException(
                code="DRAFT_NOT_FOUND",
                message="Transaction draft not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return draft

    async def update_draft(
        self,
        membership: FamilyMember,
        draft_id: UUID,
        payload: DraftUpdateRequest,
    ) -> TransactionDraft:
        draft = await self.get_draft(membership, draft_id)
        if draft.status != DraftStatus.PENDING_REVIEW:
            raise AppException(
                code="VALIDATION_ERROR",
                message="Only pending drafts can be edited.",
                status_code=status.HTTP_400_BAD_REQUEST,
            )

        updates = payload.model_dump(exclude_unset=True)
        for field, value in updates.items():
            setattr(draft, field, value)

        await self._db.commit()
        await self._db.refresh(draft)
        return draft

    async def approve_draft(
        self,
        membership: FamilyMember,
        draft_id: UUID,
        payload: DraftApproveRequest,
    ) -> tuple[TransactionDraft, Transaction]:
        draft = await self.get_draft(membership, draft_id)
        if draft.status != DraftStatus.PENDING_REVIEW:
            raise AppException(
                code="VALIDATION_ERROR",
                message="Draft has already been reviewed.",
                status_code=status.HTTP_400_BAD_REQUEST,
            )

        category_id = payload.category_id or draft.suggested_category_id
        if category_id is None:
            raise AppException(
                code="VALIDATION_ERROR",
                message="category_id is required to approve a draft.",
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            )

        category = await self._category_repo.get_active_in_family(
            family_id=membership.family_id,
            category_id=category_id,
        )
        if category is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Category not found in active family.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        amount = payload.amount if payload.amount is not None else draft.amount
        if amount <= 0:
            raise AppException(
                code="VALIDATION_ERROR",
                message="Amount must be greater than zero.",
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            )

        merchant = (
            payload.merchant if payload.merchant is not None else draft.merchant
        )
        tx_date = payload.transaction_date or draft.transaction_date
        description = (
            payload.description
            if payload.description is not None
            else draft.description
        )

        tx = await self._tx_repo.create(
            family_id=membership.family_id,
            member_id=draft.member_id,
            category_id=category.id,
            transaction_type=category.type or TransactionType.EXPENSE,
            source=draft.source_type,
            amount=amount,
            transaction_date=tx_date,
            merchant=merchant,
            description=description,
            commit=False,
        )

        draft.merchant = merchant
        draft.amount = amount
        draft.transaction_date = tx_date
        draft.suggested_category_id = category.id
        draft.description = description
        draft.status = DraftStatus.APPROVED
        draft.reviewed_by = membership.id
        draft.reviewed_at = datetime.now(UTC)

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction_draft",
            entity_id=draft.id,
            action="DRAFT_APPROVED",
            new_value={"transaction_id": str(tx.id), "amount": str(amount)},
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction",
            entity_id=tx.id,
            action="TRANSACTION_CREATED",
            new_value={
                "source": draft.source_type.value,
                "amount": str(amount),
                "merchant": merchant,
            },
            commit=False,
        )

        await self._db.commit()
        await self._db.refresh(draft)
        await self._db.refresh(tx)
        return draft, tx

    async def reject_draft(
        self,
        membership: FamilyMember,
        draft_id: UUID,
    ) -> TransactionDraft:
        draft = await self.get_draft(membership, draft_id)
        if draft.status != DraftStatus.PENDING_REVIEW:
            raise AppException(
                code="VALIDATION_ERROR",
                message="Draft has already been reviewed.",
                status_code=status.HTTP_400_BAD_REQUEST,
            )

        draft.status = DraftStatus.REJECTED
        draft.reviewed_by = membership.id
        draft.reviewed_at = datetime.now(UTC)

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction_draft",
            entity_id=draft.id,
            action="DRAFT_REJECTED",
            new_value={"status": "rejected"},
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(draft)
        return draft
