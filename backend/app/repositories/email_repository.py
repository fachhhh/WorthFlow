from datetime import datetime
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.email_account import EmailAccount
from app.models.email_message import EmailMessage


class EmailRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def list_accounts(self, family_id: UUID) -> list[EmailAccount]:
        stmt = (
            select(EmailAccount)
            .where(
                EmailAccount.family_id == family_id,
                EmailAccount.is_active.is_(True),
            )
            .order_by(EmailAccount.created_at.desc())
        )
        return list((await self._db.execute(stmt)).scalars().all())

    async def get_account_in_family(
        self,
        family_id: UUID,
        account_id: UUID,
    ) -> EmailAccount | None:
        stmt = select(EmailAccount).where(
            EmailAccount.id == account_id,
            EmailAccount.family_id == family_id,
            EmailAccount.is_active.is_(True),
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()

    async def create_account(
        self,
        family_id: UUID,
        member_id: UUID,
        email_address: str,
        provider: str,
        commit: bool = True,
    ) -> EmailAccount:
        account = EmailAccount(
            family_id=family_id,
            member_id=member_id,
            email_address=email_address,
            provider=provider,
            is_active=True,
        )
        self._db.add(account)
        if commit:
            await self._db.commit()
            await self._db.refresh(account)
        else:
            await self._db.flush()
        return account

    async def deactivate_account(
        self,
        account: EmailAccount,
        commit: bool = True,
    ) -> EmailAccount:
        account.is_active = False
        if commit:
            await self._db.commit()
            await self._db.refresh(account)
        else:
            await self._db.flush()
        return account

    async def get_message_by_provider_id(
        self,
        provider_message_id: str,
    ) -> EmailMessage | None:
        stmt = select(EmailMessage).where(
            EmailMessage.provider_message_id == provider_message_id
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()

    async def create_message(
        self,
        email_account_id: UUID,
        provider_message_id: str,
        sender: str,
        subject: str,
        snippet: str | None,
        received_at: datetime,
        processing_status: str,
        commit: bool = False,
    ) -> EmailMessage:
        message = EmailMessage(
            email_account_id=email_account_id,
            provider_message_id=provider_message_id,
            sender=sender,
            subject=subject,
            snippet=snippet,
            received_at=received_at,
            processing_status=processing_status,
        )
        self._db.add(message)
        if commit:
            await self._db.commit()
            await self._db.refresh(message)
        else:
            await self._db.flush()
        return message

    async def list_messages_in_family(
        self,
        family_id: UUID,
        email_account_id: UUID | None = None,
    ) -> list[EmailMessage]:
        filters = [EmailAccount.family_id == family_id]
        if email_account_id is not None:
            filters.append(EmailMessage.email_account_id == email_account_id)

        stmt = (
            select(EmailMessage)
            .join(EmailAccount, EmailMessage.email_account_id == EmailAccount.id)
            .where(*filters)
            .order_by(EmailMessage.received_at.desc())
        )
        return list((await self._db.execute(stmt)).scalars().all())

    async def get_message_in_family(
        self,
        family_id: UUID,
        message_id: UUID,
    ) -> EmailMessage | None:
        stmt = (
            select(EmailMessage)
            .join(EmailAccount, EmailMessage.email_account_id == EmailAccount.id)
            .where(
                EmailMessage.id == message_id,
                EmailAccount.family_id == family_id,
            )
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()
