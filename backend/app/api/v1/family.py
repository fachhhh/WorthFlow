from uuid import UUID

from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import (
    get_current_membership,
    get_current_user,
    require_family_roles,
)
from app.database import get_db
from app.models.enums import FamilyRole
from app.models.family_member import FamilyMember
from app.models.user import User
from app.schemas.family import (
    FamilyCreate,
    FamilyMemberCreate,
    FamilyMemberRead,
    FamilyMemberUpdate,
    FamilyRead,
    FamilyUpdate,
)
from app.schemas.response import ApiResponse
from app.services.family_service import FamilyService


router = APIRouter(
    prefix="/family",
    tags=["Family"],
)


@router.post(
    "",
    response_model=ApiResponse[FamilyRead],
    status_code=status.HTTP_201_CREATED,
)
async def create_family(
    payload: FamilyCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[FamilyRead]:
    family = await FamilyService(db).create_family_for_user(
        user=current_user,
        payload=payload,
    )
    return ApiResponse(data=FamilyRead.model_validate(family))


@router.get("", response_model=ApiResponse[FamilyRead])
async def get_family(
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[FamilyRead]:
    family = await FamilyService(db).get_family(membership)
    return ApiResponse(data=FamilyRead.model_validate(family))


@router.patch("", response_model=ApiResponse[FamilyRead])
async def update_family(
    payload: FamilyUpdate,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[FamilyRead]:
    family = await FamilyService(db).update_family(membership, payload)
    return ApiResponse(data=FamilyRead.model_validate(family))


@router.get("/members", response_model=ApiResponse[list[FamilyMemberRead]])
async def list_family_members(
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[FamilyMemberRead]]:
    members = await FamilyService(db).list_members(membership)
    return ApiResponse(
        data=[FamilyMemberRead.model_validate(item) for item in members]
    )


@router.post(
    "/members",
    response_model=ApiResponse[FamilyMemberRead],
    status_code=status.HTTP_201_CREATED,
)
async def add_family_member(
    payload: FamilyMemberCreate,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[FamilyMemberRead]:
    member = await FamilyService(db).add_member(membership, payload)
    return ApiResponse(data=FamilyMemberRead.model_validate(member))


@router.patch(
    "/members/{member_id}",
    response_model=ApiResponse[FamilyMemberRead],
)
async def update_family_member(
    member_id: UUID,
    payload: FamilyMemberUpdate,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[FamilyMemberRead]:
    member = await FamilyService(db).update_member(
        membership=membership,
        member_id=member_id,
        payload=payload,
    )
    return ApiResponse(data=FamilyMemberRead.model_validate(member))


@router.delete(
    "/members/{member_id}",
    response_model=ApiResponse[FamilyMemberRead],
)
async def archive_family_member(
    member_id: UUID,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[FamilyMemberRead]:
    member = await FamilyService(db).archive_member(
        membership=membership,
        member_id=member_id,
    )
    return ApiResponse(
        data=FamilyMemberRead.model_validate(member),
        message="Family member archived.",
    )
