from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user
from app.database import get_db
from app.models.user import User
from app.repositories.family_repository import FamilyRepository
from app.schemas.auth import (
    ActiveMembershipRead,
    AuthMeResponse,
    LogoutResponse,
)
from app.schemas.response import ApiResponse


router = APIRouter(
    prefix="/auth",
    tags=["Auth"],
)


@router.get("/me", response_model=ApiResponse[AuthMeResponse])
async def get_me(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AuthMeResponse]:
    membership = await FamilyRepository(db).get_active_membership_for_user(
        current_user.id
    )
    active_membership = (
        ActiveMembershipRead.model_validate(membership)
        if membership is not None
        else None
    )
    return ApiResponse(
        data=AuthMeResponse(
            id=current_user.id,
            auth_user_id=current_user.auth_user_id,
            email=current_user.email,
            status=current_user.status,
            active_membership=active_membership,
            created_at=current_user.created_at,
        )
    )


@router.post("/logout", response_model=ApiResponse[LogoutResponse])
async def logout(
    _current_user: User = Depends(get_current_user),
) -> ApiResponse[LogoutResponse]:
    return ApiResponse(
        data=LogoutResponse(logged_out=True),
        message="Logged out successfully.",
    )
