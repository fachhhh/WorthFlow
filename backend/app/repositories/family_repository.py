from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.enums import FamilyRole
from app.models.family import Family
from app.models.family_member import FamilyMember


class FamilyRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def get_by_id(self, family_id: UUID) -> Family | None:
        result = await self._db.execute(
            select(Family).where(Family.id == family_id)
        )
        return result.scalar_one_or_none()

    async def create_family_with_owner(
        self,
        name: str,
        currency_code: str,
        owner_user_id: UUID,
        owner_display_name: str,
    ) -> tuple[Family, FamilyMember]:
        family = Family(name=name, currency_code=currency_code)
        self._db.add(family)
        await self._db.flush()

        member = FamilyMember(
            family_id=family.id,
            user_id=owner_user_id,
            display_name=owner_display_name,
            role=FamilyRole.OWNER,
            is_archived=False,
        )
        self._db.add(member)
        await self._db.commit()
        await self._db.refresh(family)
        await self._db.refresh(member)
        return family, member

    async def update_family(
        self,
        family: Family,
        name: str | None = None,
        currency_code: str | None = None,
    ) -> Family:
        if name is not None:
            family.name = name
        if currency_code is not None:
            family.currency_code = currency_code

        await self._db.commit()
        await self._db.refresh(family)
        return family

    async def get_active_membership_for_user(
        self,
        user_id: UUID,
    ) -> FamilyMember | None:
        result = await self._db.execute(
            select(FamilyMember)
            .where(
                FamilyMember.user_id == user_id,
                FamilyMember.is_archived.is_(False),
            )
            .order_by(FamilyMember.created_at.asc())
        )
        return result.scalars().first()

    async def list_active_members(
        self,
        family_id: UUID,
    ) -> list[FamilyMember]:
        result = await self._db.execute(
            select(FamilyMember)
            .where(
                FamilyMember.family_id == family_id,
                FamilyMember.is_archived.is_(False),
            )
            .order_by(FamilyMember.joined_at.asc())
        )
        return list(result.scalars().all())

    async def get_member_in_family(
        self,
        family_id: UUID,
        member_id: UUID,
    ) -> FamilyMember | None:
        result = await self._db.execute(
            select(FamilyMember).where(
                FamilyMember.id == member_id,
                FamilyMember.family_id == family_id,
                FamilyMember.is_archived.is_(False),
            )
        )
        return result.scalar_one_or_none()

    async def create_member(
        self,
        family_id: UUID,
        display_name: str,
        role: FamilyRole,
        user_id: UUID | None = None,
    ) -> FamilyMember:
        member = FamilyMember(
            family_id=family_id,
            user_id=user_id,
            display_name=display_name,
            role=role,
            is_archived=False,
        )
        self._db.add(member)
        await self._db.commit()
        await self._db.refresh(member)
        return member

    async def update_member(
        self,
        member: FamilyMember,
        display_name: str | None = None,
        role: FamilyRole | None = None,
    ) -> FamilyMember:
        if display_name is not None:
            member.display_name = display_name
        if role is not None:
            member.role = role

        await self._db.commit()
        await self._db.refresh(member)
        return member

    async def archive_member(self, member: FamilyMember) -> FamilyMember:
        member.is_archived = True
        await self._db.commit()
        await self._db.refresh(member)
        return member

    async def count_active_owners(self, family_id: UUID) -> int:
        result = await self._db.execute(
            select(func.count(FamilyMember.id)).where(
                FamilyMember.family_id == family_id,
                FamilyMember.role == FamilyRole.OWNER,
                FamilyMember.is_archived.is_(False),
            )
        )
        return int(result.scalar_one())
