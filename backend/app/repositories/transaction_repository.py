from datetime import datetime
from decimal import Decimal
from uuid import UUID

from sqlalchemy import asc, desc, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.enums import TransactionSource, TransactionType
from app.models.transaction import Transaction


SORT_COLUMN_MAP = {
    "transaction_date": Transaction.transaction_date,
    "amount": Transaction.amount,
    "created_at": Transaction.created_at,
}


class TransactionRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def list_filtered(
        self,
        family_id: UUID,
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
        filters = [
            Transaction.family_id == family_id,
            Transaction.is_archived.is_(False),
        ]

        if category_id is not None:
            filters.append(Transaction.category_id == category_id)
        if member_id is not None:
            filters.append(Transaction.member_id == member_id)
        if asset_id is not None:
            filters.append(
                or_(
                    Transaction.source_asset_id == asset_id,
                    Transaction.destination_asset_id == asset_id,
                )
            )
        if transaction_type is not None:
            filters.append(Transaction.transaction_type == transaction_type)
        if start_date is not None:
            filters.append(Transaction.transaction_date >= start_date)
        if end_date is not None:
            filters.append(Transaction.transaction_date <= end_date)
        if search:
            pattern = f"%{search.strip()}%"
            filters.append(
                or_(
                    Transaction.merchant.ilike(pattern),
                    Transaction.description.ilike(pattern),
                )
            )

        count_stmt = select(func.count(Transaction.id)).where(*filters)
        total = int((await self._db.execute(count_stmt)).scalar_one())

        sort_column = SORT_COLUMN_MAP.get(sort, Transaction.transaction_date)
        order_expr = asc(sort_column) if order == "asc" else desc(sort_column)

        offset = (page - 1) * limit
        stmt = (
            select(Transaction)
            .where(*filters)
            .order_by(order_expr, Transaction.created_at.desc())
            .offset(offset)
            .limit(limit)
        )
        items = list((await self._db.execute(stmt)).scalars().all())
        return items, total

    async def get_active_in_family(
        self,
        family_id: UUID,
        transaction_id: UUID,
    ) -> Transaction | None:
        stmt = select(Transaction).where(
            Transaction.id == transaction_id,
            Transaction.family_id == family_id,
            Transaction.is_archived.is_(False),
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()

    async def create(
        self,
        family_id: UUID,
        member_id: UUID,
        category_id: UUID,
        transaction_type: TransactionType,
        source: TransactionSource,
        amount: Decimal,
        transaction_date: datetime,
        source_asset_id: UUID | None = None,
        destination_asset_id: UUID | None = None,
        merchant: str | None = None,
        description: str | None = None,
        attachment_url: str | None = None,
        commit: bool = True,
    ) -> Transaction:
        tx = Transaction(
            family_id=family_id,
            member_id=member_id,
            category_id=category_id,
            source_asset_id=source_asset_id,
            destination_asset_id=destination_asset_id,
            transaction_type=transaction_type,
            source=source,
            amount=amount,
            transaction_date=transaction_date,
            merchant=merchant,
            description=description,
            attachment_url=attachment_url,
            is_archived=False,
        )
        self._db.add(tx)
        if commit:
            await self._db.commit()
            await self._db.refresh(tx)
        else:
            await self._db.flush()
        return tx

    async def update(
        self,
        tx: Transaction,
        updates: dict[str, object],
        commit: bool = True,
    ) -> Transaction:
        for field, value in updates.items():
            setattr(tx, field, value)

        if commit:
            await self._db.commit()
            await self._db.refresh(tx)
        else:
            await self._db.flush()
        return tx

    async def archive(
        self,
        tx: Transaction,
        commit: bool = True,
    ) -> Transaction:
        tx.is_archived = True
        if commit:
            await self._db.commit()
            await self._db.refresh(tx)
        else:
            await self._db.flush()
        return tx
