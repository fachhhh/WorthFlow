from datetime import UTC, datetime
from decimal import Decimal
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.enums import DraftStatus, OCRJobStatus, TransactionSource
from app.models.ocr_job import OCRJob
from app.models.receipt import Receipt
from app.models.transaction_draft import TransactionDraft


class OCRRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def create_receipt(
        self,
        family_id: UUID,
        member_id: UUID,
        image_url: str,
        commit: bool = False,
    ) -> Receipt:
        receipt = Receipt(
            family_id=family_id,
            member_id=member_id,
            image_url=image_url,
            upload_status="uploaded",
        )
        self._db.add(receipt)
        if commit:
            await self._db.commit()
            await self._db.refresh(receipt)
        else:
            await self._db.flush()
        return receipt

    async def create_job(
        self,
        receipt_id: UUID,
        status: OCRJobStatus = OCRJobStatus.PROCESSING,
        commit: bool = False,
    ) -> OCRJob:
        job = OCRJob(
            receipt_id=receipt_id,
            status=status,
            started_at=datetime.now(UTC),
        )
        self._db.add(job)
        if commit:
            await self._db.commit()
            await self._db.refresh(job)
        else:
            await self._db.flush()
        return job

    async def get_job_in_family(
        self,
        family_id: UUID,
        job_id: UUID,
    ) -> OCRJob | None:
        stmt = (
            select(OCRJob)
            .join(Receipt, OCRJob.receipt_id == Receipt.id)
            .where(OCRJob.id == job_id, Receipt.family_id == family_id)
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()


class DraftRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def list_in_family(
        self,
        family_id: UUID,
        status: DraftStatus | None = None,
        source_type: TransactionSource | None = None,
    ) -> list[TransactionDraft]:
        filters = [TransactionDraft.family_id == family_id]
        if status is not None:
            filters.append(TransactionDraft.status == status)
        if source_type is not None:
            filters.append(TransactionDraft.source_type == source_type)

        stmt = (
            select(TransactionDraft)
            .where(*filters)
            .order_by(TransactionDraft.created_at.desc())
        )
        return list((await self._db.execute(stmt)).scalars().all())

    async def get_in_family(
        self,
        family_id: UUID,
        draft_id: UUID,
    ) -> TransactionDraft | None:
        stmt = select(TransactionDraft).where(
            TransactionDraft.id == draft_id,
            TransactionDraft.family_id == family_id,
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()

    async def create(
        self,
        family_id: UUID,
        member_id: UUID,
        source_type: TransactionSource,
        source_reference_id: UUID | None,
        merchant: str | None,
        amount: Decimal,
        transaction_date: datetime,
        suggested_category_id: UUID | None = None,
        description: str | None = None,
        commit: bool = False,
    ) -> TransactionDraft:
        draft = TransactionDraft(
            family_id=family_id,
            member_id=member_id,
            source_type=source_type,
            source_reference_id=source_reference_id,
            merchant=merchant,
            amount=amount,
            transaction_date=transaction_date,
            suggested_category_id=suggested_category_id,
            description=description,
            status=DraftStatus.PENDING_REVIEW,
        )
        self._db.add(draft)
        if commit:
            await self._db.commit()
            await self._db.refresh(draft)
        else:
            await self._db.flush()
        return draft
