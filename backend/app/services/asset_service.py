from decimal import Decimal
from typing import Any
from uuid import UUID

from fastapi import status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.models.asset import Asset
from app.models.asset_valuation import AssetValuation
from app.models.enums import AssetType
from app.models.family_member import FamilyMember
from app.repositories.asset_repository import AssetRepository
from app.repositories.family_repository import FamilyRepository
from app.schemas.asset import (
    AssetCreate,
    AssetSummaryRead,
    AssetUpdate,
    AssetValuationCreate,
)
from app.services.audit_log_service import AuditLogService


def _asset_snapshot(asset: Asset) -> dict[str, Any]:
    return {
        "name": asset.name,
        "asset_type": asset.asset_type.value,
        "owner_member_id": (
            str(asset.owner_member_id) if asset.owner_member_id else None
        ),
        "institution": asset.institution,
        "account_number_last4": asset.account_number_last4,
        "initial_balance": str(asset.initial_balance),
        "current_balance": str(asset.current_balance),
        "currency_code": asset.currency_code,
        "is_archived": asset.is_archived,
    }


class AssetService:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db
        self._repo = AssetRepository(db)
        self._family_repo = FamilyRepository(db)
        self._audit = AuditLogService(db)

    async def list_assets(
        self,
        membership: FamilyMember,
        asset_type: AssetType | None = None,
        owner_member_id: UUID | None = None,
    ) -> list[Asset]:
        return await self._repo.list_active(
            family_id=membership.family_id,
            asset_type=asset_type,
            owner_member_id=owner_member_id,
        )

    async def get_summary(self, membership: FamilyMember) -> AssetSummaryRead:
        assets = await self._repo.list_active(family_id=membership.family_id)
        total_assets = Decimal("0.00")
        total_liabilities = Decimal("0.00")
        by_type: dict[str, Decimal] = {}

        for item in assets:
            key = item.asset_type.value
            by_type[key] = by_type.get(key, Decimal("0.00")) + item.current_balance
            if item.asset_type == AssetType.LOAN:
                total_liabilities += item.current_balance
            else:
                total_assets += item.current_balance

        return AssetSummaryRead(
            total_assets=total_assets,
            total_liabilities=total_liabilities,
            net_worth=total_assets - total_liabilities,
            asset_count=len(assets),
            by_type=by_type,
        )

    async def get_asset(
        self,
        membership: FamilyMember,
        asset_id: UUID,
    ) -> Asset:
        asset = await self._repo.get_active_in_family(
            family_id=membership.family_id,
            asset_id=asset_id,
        )
        if asset is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Asset not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return asset

    async def create_asset(
        self,
        membership: FamilyMember,
        payload: AssetCreate,
    ) -> Asset:
        if payload.owner_member_id is not None:
            owner_member = await self._family_repo.get_member_in_family(
                family_id=membership.family_id,
                member_id=payload.owner_member_id,
            )
            if owner_member is None:
                raise AppException(
                    code="RESOURCE_NOT_FOUND",
                    message="Owner member not found in active family.",
                    status_code=status.HTTP_404_NOT_FOUND,
                )

        current_balance = (
            payload.current_balance
            if payload.current_balance is not None
            else payload.initial_balance
        )
        asset = await self._repo.create(
            family_id=membership.family_id,
            owner_member_id=payload.owner_member_id,
            name=payload.name,
            asset_type=payload.asset_type,
            institution=payload.institution,
            account_number_last4=payload.account_number_last4,
            initial_balance=payload.initial_balance,
            current_balance=current_balance,
            currency_code=payload.currency_code,
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="asset",
            entity_id=asset.id,
            action="ASSET_CREATED",
            old_value=None,
            new_value=_asset_snapshot(asset),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(asset)
        return asset

    async def update_asset(
        self,
        membership: FamilyMember,
        asset_id: UUID,
        payload: AssetUpdate,
    ) -> Asset:
        asset = await self.get_asset(membership, asset_id)
        old_snapshot = _asset_snapshot(asset)
        updates = payload.model_dump(exclude_unset=True)

        if "owner_member_id" in updates and updates["owner_member_id"] is not None:
            owner_member = await self._family_repo.get_member_in_family(
                family_id=membership.family_id,
                member_id=updates["owner_member_id"],
            )
            if owner_member is None:
                raise AppException(
                    code="RESOURCE_NOT_FOUND",
                    message="Owner member not found in active family.",
                    status_code=status.HTTP_404_NOT_FOUND,
                )

        await self._repo.update(asset=asset, updates=updates, commit=False)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="asset",
            entity_id=asset.id,
            action="ASSET_UPDATED",
            old_value=old_snapshot,
            new_value=_asset_snapshot(asset),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(asset)
        return asset

    async def archive_asset(
        self,
        membership: FamilyMember,
        asset_id: UUID,
    ) -> Asset:
        asset = await self.get_asset(membership, asset_id)
        old_snapshot = _asset_snapshot(asset)

        await self._repo.archive(asset=asset, commit=False)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="asset",
            entity_id=asset.id,
            action="ASSET_ARCHIVED",
            old_value=old_snapshot,
            new_value=_asset_snapshot(asset),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(asset)
        return asset

    async def list_valuations(
        self,
        membership: FamilyMember,
        asset_id: UUID,
    ) -> list[AssetValuation]:
        asset = await self.get_asset(membership, asset_id)
        return await self._repo.list_valuations(asset.id)

    async def add_valuation(
        self,
        membership: FamilyMember,
        asset_id: UUID,
        payload: AssetValuationCreate,
    ) -> AssetValuation:
        asset = await self.get_asset(membership, asset_id)
        old_snapshot = _asset_snapshot(asset)

        valuation = await self._repo.create_valuation(
            asset_id=asset.id,
            valuation_amount=payload.valuation_amount,
            valuation_date=payload.valuation_date,
            notes=payload.notes,
            commit=False,
        )
        await self._repo.update(
            asset=asset,
            updates={"current_balance": payload.valuation_amount},
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="asset",
            entity_id=asset.id,
            action="ASSET_VALUATION_UPDATED",
            old_value=old_snapshot,
            new_value={
                **_asset_snapshot(asset),
                "valuation_id": str(valuation.id),
                "valuation_date": valuation.valuation_date.isoformat(),
            },
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(valuation)
        return valuation
