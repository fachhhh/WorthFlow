from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.category import Category
from app.models.enums import TransactionType


class CategoryRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def list_active(
        self,
        family_id: UUID,
        category_type: TransactionType | None = None,
        search: str | None = None,
    ) -> list[Category]:
        filters = [
            Category.family_id == family_id,
            Category.is_archived.is_(False),
        ]
        if category_type is not None:
            filters.append(Category.type == category_type)
        if search:
            filters.append(Category.name.ilike(f"%{search.strip()}%"))

        stmt = select(Category).where(*filters).order_by(Category.name.asc())
        return list((await self._db.execute(stmt)).scalars().all())

    async def get_active_in_family(
        self,
        family_id: UUID,
        category_id: UUID,
    ) -> Category | None:
        stmt = select(Category).where(
            Category.id == category_id,
            Category.family_id == family_id,
            Category.is_archived.is_(False),
        )
        return (await self._db.execute(stmt)).scalar_one_or_none()

    async def create(
        self,
        family_id: UUID,
        name: str,
        category_type: TransactionType,
        icon: str | None = None,
        color: str | None = None,
        commit: bool = True,
    ) -> Category:
        category = Category(
            family_id=family_id,
            name=name,
            type=category_type,
            icon=icon,
            color=color,
            is_archived=False,
        )
        self._db.add(category)
        if commit:
            await self._db.commit()
            await self._db.refresh(category)
        else:
            await self._db.flush()
        return category

    async def update(
        self,
        category: Category,
        name: str | None = None,
        category_type: TransactionType | None = None,
        icon: str | None = None,
        color: str | None = None,
        commit: bool = True,
    ) -> Category:
        if name is not None:
            category.name = name
        if category_type is not None:
            category.type = category_type
        if icon is not None:
            category.icon = icon
        if color is not None:
            category.color = color

        if commit:
            await self._db.commit()
            await self._db.refresh(category)
        else:
            await self._db.flush()
        return category

    async def archive(
        self,
        category: Category,
        commit: bool = True,
    ) -> Category:
        category.is_archived = True
        if commit:
            await self._db.commit()
            await self._db.refresh(category)
        else:
            await self._db.flush()
        return category
