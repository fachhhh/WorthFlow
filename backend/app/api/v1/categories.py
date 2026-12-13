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
from app.schemas.category import CategoryCreate, CategoryRead, CategoryUpdate
from app.schemas.response import ApiResponse
from app.services.category_service import CategoryService


router = APIRouter(
    prefix="/categories",
    tags=["Categories"],
)


@router.get("", response_model=ApiResponse[list[CategoryRead]])
async def list_categories(
    type: TransactionType | None = Query(default=None),
    search: str | None = Query(default=None, max_length=120),
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[CategoryRead]]:
    categories = await CategoryService(db).list_categories(
        membership=membership,
        category_type=type,
        search=search,
    )
    return ApiResponse(
        data=[CategoryRead.model_validate(item) for item in categories]
    )


@router.post(
    "",
    response_model=ApiResponse[CategoryRead],
    status_code=status.HTTP_201_CREATED,
)
async def create_category(
    payload: CategoryCreate,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[CategoryRead]:
    category = await CategoryService(db).create_category(membership, payload)
    return ApiResponse(data=CategoryRead.model_validate(category))


@router.patch("/{category_id}", response_model=ApiResponse[CategoryRead])
async def update_category(
    category_id: UUID,
    payload: CategoryUpdate,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[CategoryRead]:
    category = await CategoryService(db).update_category(
        membership=membership,
        category_id=category_id,
        payload=payload,
    )
    return ApiResponse(data=CategoryRead.model_validate(category))


@router.delete("/{category_id}", response_model=ApiResponse[CategoryRead])
async def archive_category(
    category_id: UUID,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[CategoryRead]:
    category = await CategoryService(db).archive_category(
        membership=membership,
        category_id=category_id,
    )
    return ApiResponse(
        data=CategoryRead.model_validate(category),
        message="Category archived.",
    )
