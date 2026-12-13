from datetime import UTC, datetime
from uuid import UUID

from fastapi import status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.models.email_account import EmailAccount
from app.models.email_message import EmailMessage
from app.models.enums import TransactionSource
from app.models.family_member import FamilyMember
from app.models.transaction_draft import TransactionDraft
from app.repositories.email_repository import EmailRepository
from app.repositories.ocr_repository import DraftRepository
from app.schemas.email import EmailAccountCreate, EmailSyncRequest
from app.services.audit_log_service import AuditLogService
from app.services.email_parser import CompositeBankEmailParser


class EmailIngestionService:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db
        self._repo = EmailRepository(db)
        self._draft_repo = DraftRepository(db)
        self._audit = AuditLogService(db)
        self._parser = CompositeBankEmailParser()

    async def list_accounts(
        self,
        membership: FamilyMember,
    ) -> list[EmailAccount]:
        return await self._repo.list_accounts(membership.family_id)

    async def add_account(
        self,
        membership: FamilyMember,
        payload: EmailAccountCreate,
    ) -> EmailAccount:
        return await self._repo.create_account(
            family_id=membership.family_id,
            member_id=membership.id,
            email_address=payload.email_address,
            provider=payload.provider,
        )

    async def delete_account(
        self,
        membership: FamilyMember,
        account_id: UUID,
    ) -> EmailAccount:
        account = await self._repo.get_account_in_family(
            family_id=membership.family_id,
            account_id=account_id,
        )
        if account is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Email account not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return await self._repo.deactivate_account(account)

    async def sync_messages(
        self,
        membership: FamilyMember,
        payload: EmailSyncRequest,
    ) -> tuple[int, int, int, list[TransactionDraft]]:
        account = await self._repo.get_account_in_family(
            family_id=membership.family_id,
            account_id=payload.email_account_id,
        )
        if account is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Email account not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="email_account",
            entity_id=account.id,
            action="EMAIL_SYNC_STARTED",
            new_value={"incoming_count": len(payload.messages)},
            commit=False,
        )

        parsed_count = 0
        ignored_count = 0
        skipped_duplicates = 0
        created_drafts: list[TransactionDraft] = []

        for incoming in payload.messages:
            existing = await self._repo.get_message_by_provider_id(
                incoming.provider_message_id
            )
            if existing is not None:
                skipped_duplicates += 1
                continue

            parsed = self._parser.parse(
                sender=incoming.sender,
                subject=incoming.subject,
                body=incoming.body,
                received_at=incoming.received_at,
            )
            snippet = incoming.body.strip()[:240]

            if parsed is None:
                await self._repo.create_message(
                    email_account_id=account.id,
                    provider_message_id=incoming.provider_message_id,
                    sender=incoming.sender,
                    subject=incoming.subject,
                    snippet=snippet,
                    received_at=incoming.received_at,
                    processing_status="ignored",
                    commit=False,
                )
                ignored_count += 1
                continue

            msg = await self._repo.create_message(
                email_account_id=account.id,
                provider_message_id=incoming.provider_message_id,
                sender=incoming.sender,
                subject=incoming.subject,
                snippet=snippet,
                received_at=incoming.received_at,
                processing_status="parsed",
                commit=False,
            )

            draft = await self._draft_repo.create(
                family_id=membership.family_id,
                member_id=membership.id,
                source_type=TransactionSource.EMAIL,
                source_reference_id=msg.id,
                merchant=parsed.merchant,
                amount=parsed.amount,
                transaction_date=parsed.transaction_date,
                description=parsed.description,
                commit=False,
            )
            created_drafts.append(draft)
            parsed_count += 1

            await self._audit.record(
                family_id=membership.family_id,
                member_id=membership.id,
                entity_type="email_message",
                entity_id=msg.id,
                action="EMAIL_PARSED",
                new_value={
                    "provider_message_id": msg.provider_message_id,
                    "draft_id": str(draft.id),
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
                    "source_type": "email",
                    "merchant": draft.merchant,
                    "amount": str(draft.amount),
                },
                commit=False,
            )

        account.last_sync_at = datetime.now(UTC)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="email_account",
            entity_id=account.id,
            action="EMAIL_SYNC_COMPLETED",
            new_value={
                "parsed_count": parsed_count,
                "ignored_count": ignored_count,
                "skipped_duplicates": skipped_duplicates,
            },
            commit=False,
        )
        await self._db.commit()
        for draft in created_drafts:
            await self._db.refresh(draft)

        return parsed_count, ignored_count, skipped_duplicates, created_drafts

    async def list_messages(
        self,
        membership: FamilyMember,
        email_account_id: UUID | None = None,
    ) -> list[EmailMessage]:
        return await self._repo.list_messages_in_family(
            family_id=membership.family_id,
            email_account_id=email_account_id,
        )

    async def get_message(
        self,
        membership: FamilyMember,
        message_id: UUID,
    ) -> EmailMessage:
        message = await self._repo.get_message_in_family(
            family_id=membership.family_id,
            message_id=message_id,
        )
        if message is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Email message not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return message
