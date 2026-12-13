from uuid import UUID

from fastapi import status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.models.enums import FamilyRole
from app.models.family import Family
from app.models.family_member import FamilyMember
from app.models.user import User
from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.schemas.family import (
    FamilyCreate,
    FamilyMemberCreate,
    FamilyMemberUpdate,
    FamilyUpdate,
)


class FamilyService:
    def __init__(self, db: AsyncSession) -> None:
        self._family_repo = FamilyRepository(db)
        self._user_repo = UserRepository(db)

    async def create_family_for_user(
        self,
        user: User,
        payload: FamilyCreate,
    ) -> Family:
        existing = await self._family_repo.get_active_membership_for_user(user.id)
        if existing is not None:
            raise AppException(
                code="VALIDATION_ERROR",
                message="User already belongs to an active family workspace.",
                status_code=status.HTTP_409_CONFLICT,
            )

        family, _member = await self._family_repo.create_family_with_owner(
            name=payload.name,
            currency_code=payload.currency_code,
            owner_user_id=user.id,
            owner_display_name=payload.owner_display_name,
        )
        return family

    async def get_family(self, membership: FamilyMember) -> Family:
        family = await self._family_repo.get_by_id(membership.family_id)
        if family is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Family not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return family

    async def update_family(
        self,
        membership: FamilyMember,
        payload: FamilyUpdate,
    ) -> Family:
        family = await self.get_family(membership)
        return await self._family_repo.update_family(
            family=family,
            name=payload.name,
            currency_code=payload.currency_code,
        )

    async def list_members(
        self,
        membership: FamilyMember,
    ) -> list[FamilyMember]:
        return await self._family_repo.list_active_members(membership.family_id)

    async def add_member(
        self,
        membership: FamilyMember,
        payload: FamilyMemberCreate,
    ) -> FamilyMember:
        if payload.user_id is not None:
            target_user = await self._user_repo.get_by_id(payload.user_id)
            if target_user is None:
                raise AppException(
                    code="RESOURCE_NOT_FOUND",
                    message="Referenced user was not found.",
                    status_code=status.HTTP_404_NOT_FOUND,
                )

            existing = await self._family_repo.get_active_membership_for_user(
                payload.user_id
            )
            if existing is not None:
                raise AppException(
                    code="VALIDATION_ERROR",
                    message="User already belongs to an active family workspace.",
                    status_code=status.HTTP_409_CONFLICT,
                )

        return await self._family_repo.create_member(
            family_id=membership.family_id,
            display_name=payload.display_name,
            role=payload.role,
            user_id=payload.user_id,
        )

    async def update_member(
        self,
        membership: FamilyMember,
        member_id: UUID,
        payload: FamilyMemberUpdate,
    ) -> FamilyMember:
        target = await self._family_repo.get_member_in_family(
            family_id=membership.family_id,
            member_id=member_id,
        )
        if target is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Family member not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        if (
            target.role == FamilyRole.OWNER
            and payload.role is not None
            and payload.role != FamilyRole.OWNER
        ):
            owner_count = await self._family_repo.count_active_owners(
                membership.family_id
            )
            if owner_count <= 1:
                raise AppException(
                    code="VALIDATION_ERROR",
                    message="Cannot demote the last active family owner.",
                    status_code=status.HTTP_400_BAD_REQUEST,
                )

        return await self._family_repo.update_member(
            member=target,
            display_name=payload.display_name,
            role=payload.role,
        )

    async def archive_member(
        self,
        membership: FamilyMember,
        member_id: UUID,
    ) -> FamilyMember:
        target = await self._family_repo.get_member_in_family(
            family_id=membership.family_id,
            member_id=member_id,
        )
        if target is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Family member not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        if target.role == FamilyRole.OWNER:
            owner_count = await self._family_repo.count_active_owners(
                membership.family_id
            )
            if owner_count <= 1:
                raise AppException(
                    code="VALIDATION_ERROR",
                    message="Cannot archive the last active family owner.",
                    status_code=status.HTTP_400_BAD_REQUEST,
                )

        return await self._family_repo.archive_member(target)
