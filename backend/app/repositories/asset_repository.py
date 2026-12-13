from datetime import datetime
from decimal import Decimal
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.asset import Asset
from app.models.asset_valuation import AssetValuation
from app.models.enums import AssetType


class AssetRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def list_active(
        self,
        family_id: UUID,
        asset_type: AssetType | None = None,
        owner_member_id: UUID | None = None,
    ) -> list[Asset]:
        filters = [
            Asset.family_id == family_id,
            Asset.is_archived.is_(False),
        ]
        if asset_type is not None:
            filters.append(Asset.asset_type == asset_type)
        if owner_member_id is not None:
            filters.append(Asset.owner_member_id == owner_member_id)

        stmt = select(Asset).where(*filters).order_by(Asset.name.asc())
        return list((await self._db.execute(stmt)).scalars().all())

    async def get_active_in_family(
        self,
        family_id: UUID,
        asset_id: UUID,
    ) -> Asset | None:
        stmt = select(Asset).where(
            Asset.id == asset_id,
            Asset.family_id == family_id,
            Asset.is_archived.is_(False),
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()

    async def create(
        self,
        family_id: UUID,
        name: str,
        asset_type: AssetType,
        initial_balance: Decimal,
        current_balance: Decimal,
        currency_code: str,
        owner_member_id: UUID | None = None,
        institution: str | None = None,
        account_number_last4: str | None = None,
        commit: bool = True,
    ) -> Asset:
        asset = Asset(
            family_id=family_id,
            owner_member_id=owner_member_id,
            name=name,
            asset_type=asset_type,
            institution=institution,
            account_number_last4=account_number_last4,
            initial_balance=initial_balance,
            current_balance=current_balance,
            currency_code=currency_code,
            is_archived=False,
        )
        self._db.add(asset)
        if commit:
            await self._db.commit()
            await self._db.refresh(asset)
        else:
            await self._db.flush()
        return asset

    async def update(
        self,
        asset: Asset,
        updates: dict[str, object],
        commit: bool = True,
    ) -> Asset:
        for field, value in updates.items():
            setattr(asset, field, value)

        if commit:
            await self._db.commit()
            await self._db.refresh(asset)
        else:
            await self._db.flush()
        return asset

    async def archive(self, asset: Asset, commit: bool = True) -> Asset:
        asset.is_archived = True
        if commit:
            await self._db.commit()
            await self._db.refresh(asset)
        else:
            await self._db.flush()
        return asset

    async def list_valuations(self, asset_id: UUID) -> list[AssetValuation]:
        stmt = (
            select(AssetValuation)
            .where(AssetValuation.asset_id == asset_id)
            .order_by(AssetValuation.valuation_date.desc())
        )
        return list((await self._db.execute(stmt)).scalars().all())

    async def create_valuation(
        self,
        asset_id: UUID,
        valuation_amount: Decimal,
        valuation_date: datetime,
        notes: str | None = None,
        commit: bool = True,
    ) -> AssetValuation:
        valuation = AssetValuation(
            asset_id=asset_id,
            valuation_amount=valuation_amount,
            valuation_date=valuation_date,
            notes=notes,
        )
        self._db.add(valuation)
        if commit:
            await self._db.commit()
            await self._db.refresh(valuation)
        else:
            await self._db.flush()
        return valuation
