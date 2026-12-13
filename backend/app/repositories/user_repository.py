from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.enums import UserStatus
from app.models.user import User


class UserRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def get_by_id(self, user_id: UUID) -> User | None:
        result = await self._db.execute(
            select(User).where(User.id == user_id)
        )
        return result.scalar_one_or_none()

    async def get_by_auth_user_id(self, auth_user_id: UUID) -> User | None:
        result = await self._db.execute(
            select(User).where(User.auth_user_id == auth_user_id)
        )
        return result.scalar_one_or_none()

    async def get_or_create_from_auth(
        self,
        auth_user_id: UUID,
        email: str,
    ) -> User:
        user = await self.get_by_auth_user_id(auth_user_id)
        if user is not None:
            if user.email != email:
                user.email = email
                await self._db.commit()
                await self._db.refresh(user)
            return user

        user = User(
            auth_user_id=auth_user_id,
            email=email,
            status=UserStatus.ACTIVE,
        )
        self._db.add(user)
        await self._db.commit()
        await self._db.refresh(user)
        return user
