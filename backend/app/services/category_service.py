from typing import Any
from uuid import UUID

from fastapi import status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.models.category import Category
from app.models.enums import TransactionType
from app.models.family_member import FamilyMember
from app.repositories.category_repository import CategoryRepository
from app.schemas.category import CategoryCreate, CategoryUpdate
from app.services.audit_log_service import AuditLogService


def _category_snapshot(category: Category) -> dict[str, Any]:
    return {
        "name": category.name,
        "type": category.type.value,
        "icon": category.icon,
        "color": category.color,
        "is_archived": category.is_archived,
    }


class CategoryService:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db
        self._repo = CategoryRepository(db)
        self._audit = AuditLogService(db)

    async def list_categories(
        self,
        membership: FamilyMember,
        category_type: TransactionType | None = None,
        search: str | None = None,
    ) -> list[Category]:
        return await self._repo.list_active(
            family_id=membership.family_id,
            category_type=category_type,
            search=search,
        )

    async def create_category(
        self,
        membership: FamilyMember,
        payload: CategoryCreate,
    ) -> Category:
        category = await self._repo.create(
            family_id=membership.family_id,
            name=payload.name,
            category_type=payload.type,
            icon=payload.icon,
            color=payload.color,
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="category",
            entity_id=category.id,
            action="CATEGORY_CREATED",
            old_value=None,
            new_value=_category_snapshot(category),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(category)
        return category

    async def update_category(
        self,
        membership: FamilyMember,
        category_id: UUID,
        payload: CategoryUpdate,
    ) -> Category:
        category = await self._repo.get_active_in_family(
            family_id=membership.family_id,
            category_id=category_id,
        )
        if category is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Category not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        old_snapshot = _category_snapshot(category)
        await self._repo.update(
            category=category,
            name=payload.name,
            category_type=payload.type,
            icon=payload.icon,
            color=payload.color,
            commit=False,
        )
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="category",
            entity_id=category.id,
            action="CATEGORY_UPDATED",
            old_value=old_snapshot,
            new_value=_category_snapshot(category),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(category)
        return category

    async def archive_category(
        self,
        membership: FamilyMember,
        category_id: UUID,
    ) -> Category:
        category = await self._repo.get_active_in_family(
            family_id=membership.family_id,
            category_id=category_id,
        )
        if category is None:
            raise AppException(
                code="RESOURCE_NOT_FOUND",
                message="Category not found.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        old_snapshot = _category_snapshot(category)
        await self._repo.archive(category=category, commit=False)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="category",
            entity_id=category.id,
            action="CATEGORY_ARCHIVED",
            old_value=old_snapshot,
            new_value=_category_snapshot(category),
            commit=False,
        )
        await self._db.commit()
        await self._db.refresh(category)
        return category
