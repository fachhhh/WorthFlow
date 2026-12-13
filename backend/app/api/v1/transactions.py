from datetime import datetime
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import (
    get_current_membership,
    require_family_roles,
)
from app.database import get_db
from app.models.enums import FamilyRole, TransactionType
from app.models.family_member import FamilyMember
from app.schemas.response import ApiResponse, PaginatedData, PaginationMeta
from app.schemas.transaction import (
    TransactionCreate,
    TransactionRead,
    TransactionUpdate,
)
from app.services.transaction_service import TransactionService


router = APIRouter(
    prefix="/transactions",
    tags=["Transactions"],
)


@router.get("", response_model=ApiResponse[PaginatedData[TransactionRead]])
async def list_transactions(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=20, ge=1, le=100),
    category: UUID | None = Query(default=None),
    member: UUID | None = Query(default=None),
    asset: UUID | None = Query(default=None),
    transaction_type: TransactionType | None = Query(default=None),
    start_date: datetime | None = Query(default=None),
    end_date: datetime | None = Query(default=None),
    search: str | None = Query(default=None, max_length=160),
    sort: Literal["transaction_date", "amount", "created_at"] = Query(
        default="transaction_date"
    ),
    order: Literal["asc", "desc"] = Query(default="desc"),
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[PaginatedData[TransactionRead]]:
    items, total = await TransactionService(db).list_transactions(
        membership=membership,
        page=page,
        limit=limit,
        category_id=category,
        member_id=member,
        asset_id=asset,
        transaction_type=transaction_type,
        start_date=start_date,
        end_date=end_date,
        search=search,
        sort=sort,
        order=order,
    )
    return ApiResponse(
        data=PaginatedData(
            items=[TransactionRead.model_validate(item) for item in items],
            pagination=PaginationMeta.build(page=page, limit=limit, total=total),
        )
    )


@router.get("/{transaction_id}", response_model=ApiResponse[TransactionRead])
async def get_transaction(
    transaction_id: UUID,
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionRead]:
    tx = await TransactionService(db).get_transaction(
        membership=membership,
        transaction_id=transaction_id,
    )
    return ApiResponse(data=TransactionRead.model_validate(tx))


@router.post(
    "",
    response_model=ApiResponse[TransactionRead],
    status_code=status.HTTP_201_CREATED,
)
async def create_transaction(
    payload: TransactionCreate,
    membership: FamilyMember = Depends(
        require_family_roles(
            FamilyRole.OWNER,
            FamilyRole.PARENT,
            FamilyRole.CHILD,
        )
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionRead]:
    tx = await TransactionService(db).create_transaction(membership, payload)
    return ApiResponse(data=TransactionRead.model_validate(tx))


@router.patch("/{transaction_id}", response_model=ApiResponse[TransactionRead])
async def update_transaction(
    transaction_id: UUID,
    payload: TransactionUpdate,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionRead]:
    tx = await TransactionService(db).update_transaction(
        membership=membership,
        transaction_id=transaction_id,
        payload=payload,
    )
    return ApiResponse(data=TransactionRead.model_validate(tx))


@router.delete("/{transaction_id}", response_model=ApiResponse[TransactionRead])
async def archive_transaction(
    transaction_id: UUID,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionRead]:
    tx = await TransactionService(db).archive_transaction(
        membership=membership,
        transaction_id=transaction_id,
    )
    return ApiResponse(
        data=TransactionRead.model_validate(tx),
        message="Transaction archived.",
    )
