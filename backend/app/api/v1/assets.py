from uuid import UUID

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import (
    get_current_membership,
    require_family_roles,
)
from app.database import get_db
from app.models.enums import AssetType, FamilyRole
from app.models.family_member import FamilyMember
from app.schemas.asset import (
    AssetCreate,
    AssetRead,
    AssetSummaryRead,
    AssetUpdate,
    AssetValuationCreate,
    AssetValuationRead,
)
from app.schemas.response import ApiResponse
from app.services.asset_service import AssetService


router = APIRouter(
    prefix="/assets",
    tags=["Assets"],
)


@router.get("", response_model=ApiResponse[list[AssetRead]])
async def list_assets(
    asset_type: AssetType | None = Query(default=None),
    owner_member_id: UUID | None = Query(default=None),
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[AssetRead]]:
    assets = await AssetService(db).list_assets(
        membership=membership,
        asset_type=asset_type,
        owner_member_id=owner_member_id,
    )
    return ApiResponse(data=[AssetRead.model_validate(item) for item in assets])


@router.get("/summary", response_model=ApiResponse[AssetSummaryRead])
async def get_asset_summary(
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AssetSummaryRead]:
    summary = await AssetService(db).get_summary(membership)
    return ApiResponse(data=summary)


@router.get("/{asset_id}", response_model=ApiResponse[AssetRead])
async def get_asset(
    asset_id: UUID,
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AssetRead]:
    asset = await AssetService(db).get_asset(membership, asset_id)
    return ApiResponse(data=AssetRead.model_validate(asset))


@router.post(
    "",
    response_model=ApiResponse[AssetRead],
    status_code=status.HTTP_201_CREATED,
)
async def create_asset(
    payload: AssetCreate,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AssetRead]:
    asset = await AssetService(db).create_asset(membership, payload)
    return ApiResponse(data=AssetRead.model_validate(asset))


@router.patch("/{asset_id}", response_model=ApiResponse[AssetRead])
async def update_asset(
    asset_id: UUID,
    payload: AssetUpdate,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AssetRead]:
    asset = await AssetService(db).update_asset(membership, asset_id, payload)
    return ApiResponse(data=AssetRead.model_validate(asset))


@router.delete("/{asset_id}", response_model=ApiResponse[AssetRead])
async def archive_asset(
    asset_id: UUID,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AssetRead]:
    asset = await AssetService(db).archive_asset(membership, asset_id)
    return ApiResponse(
        data=AssetRead.model_validate(asset),
        message="Asset archived.",
    )


@router.get(
    "/{asset_id}/valuations",
    response_model=ApiResponse[list[AssetValuationRead]],
)
async def list_asset_valuations(
    asset_id: UUID,
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[AssetValuationRead]]:
    valuations = await AssetService(db).list_valuations(membership, asset_id)
    return ApiResponse(
        data=[AssetValuationRead.model_validate(v) for v in valuations]
    )


@router.post(
    "/{asset_id}/valuations",
    response_model=ApiResponse[AssetValuationRead],
    status_code=status.HTTP_201_CREATED,
)
async def add_asset_valuation(
    asset_id: UUID,
    payload: AssetValuationCreate,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AssetValuationRead]:
    valuation = await AssetService(db).add_valuation(
        membership,
        asset_id,
        payload,
    )
    return ApiResponse(data=AssetValuationRead.model_validate(valuation))
