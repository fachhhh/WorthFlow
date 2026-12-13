from datetime import datetime
from typing import Any
from uuid import UUID

from fastapi import status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.models.enums import TransactionType
from app.models.family_member import FamilyMember
from app.models.transaction import Transaction
from app.repositories.category_repository import CategoryRepository
from app.repositories.transaction_repository import TransactionRepository
from app.schemas.transaction import TransactionCreate, TransactionUpdate
from app.services.audit_log_service import AuditLogService


def _transaction_snapshot(tx: Transaction) -> dict[str, Any]:
    return {
        "category_id": str(tx.category_id),
        "member_id": str(tx.member_id),
        "source_asset_id": str(tx.source_asset_id) if tx.source_asset_id else None,
        "destination_asset_id": (
            str(tx.destination_asset_id) if tx.destination_asset_id else None
        ),
        "transaction_type": tx.transaction_type.value,
        "source": tx.source.value,
        "amount": str(tx.amount),
        "transaction_date": tx.transaction_date.isoformat(),
        "merchant": tx.merchant,
        "description": tx.description,
        "attachment_url": tx.attachment_url,
        "is_archived": tx.is_archived,
    }


class TransactionService:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db
        self._repo = TransactionRepository(db)
        self._category_repo = CategoryRepository(db)
        self._audit = AuditLogService(db)

    async def list_transactions(
        self,
        membership: FamilyMember,
        page: int = 1,
        limit: int = 20,
        category_id: UUID | None = None,
        member_id: UUID | None = None,
        asset_id: UUID | None = None,
        transaction_type: TransactionType | None = None,
        start_date: datetime | None = None,
        end_date: datetime | None = None,
        search: str | None = None,
        sort: str = "transaction_date",
        order: str = "desc",
    ) -> tuple[list[Transaction], int]:
        return await self._repo.list_filtered(
            family_id=membership.family_id,
            page=page,
            limit=limit,
            category_id=category_id,
            member_id=member_id,
            asset_id=asset_id,
            transaction_type=transaction_type,
            start_date=start_date,
            end_date=end_date,
            search=search,
            sort=sort,
            order=order,
        )

    async def get_transaction(
        self,
        membership: FamilyMember,
        transaction_id: UUID,
    ) -> Transaction:
        tx = await self._repo.get_active_in_family(
            family_id=membership.family_id,
            transaction_id=transaction_id,
        )
        if tx is None:
            raise AppException(
                code="TRANSACTION_NOT_FOUND",
                message="Transaction not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return tx

    async def create_transaction(
        self,
        membership: FamilyMember,
        payload: TransactionCreate,
    ) -> Transaction:
        category = await self._category_repo.get_active_in_family(
            family_id=membership.family_id,
            category_id=payload.category_id,
        )
        if category is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Category not found in active family.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        tx_type = payload.transaction_type or category.type
        tx = await self._repo.create(
            family_id=membership.family_id,
            member_id=membership.id,
            category_id=category.id,
            transaction_type=tx_type,
            source=payload.source,
            amount=payload.amount,
            transaction_date=payload.transaction_date,
            source_asset_id=payload.source_asset_id,
            destination_asset_id=payload.destination_asset_id,
            merchant=payload.merchant,
            description=payload.description,
            attachment_url=payload.attachment_url,
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction",
            entity_id=tx.id,
            action="TRANSACTION_CREATED",
            old_value=None,
            new_value=_transaction_snapshot(tx),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(tx)
        return tx

    async def update_transaction(
        self,
        membership: FamilyMember,
        transaction_id: UUID,
        payload: TransactionUpdate,
    ) -> Transaction:
        tx = await self.get_transaction(membership, transaction_id)
        old_snapshot = _transaction_snapshot(tx)

        updates = payload.model_dump(exclude_unset=True)
        if "category_id" in updates and updates["category_id"] is not None:
            category = await self._category_repo.get_active_in_family(
                family_id=membership.family_id,
                category_id=updates["category_id"],
            )
            if category is None:
                raise AppException(
                    code="RESOURCE_NOT_FOUND",
                    message="Category not found in active family.",
                    status_code=status.HTTP_404_NOT_FOUND,
                )

        await self._repo.update(tx=tx, updates=updates, commit=False)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction",
            entity_id=tx.id,
            action="TRANSACTION_UPDATED",
            old_value=old_snapshot,
            new_value=_transaction_snapshot(tx),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(tx)
        return tx

    async def archive_transaction(
        self,
        membership: FamilyMember,
        transaction_id: UUID,
    ) -> Transaction:
        tx = await self.get_transaction(membership, transaction_id)
        old_snapshot = _transaction_snapshot(tx)

        await self._repo.archive(tx=tx, commit=False)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="transaction",
            entity_id=tx.id,
            action="TRANSACTION_ARCHIVED",
            old_value=old_snapshot,
            new_value=_transaction_snapshot(tx),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(tx)
        return tx
