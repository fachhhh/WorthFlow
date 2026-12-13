from typing import Any
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.audit_log import AuditLog


class AuditLogRepository:
    def __init__(self, db: AsyncSession) -> None:
        self._db = db

    async def create(
        self,
        family_id: UUID,
        member_id: UUID | None,
        entity_type: str,
        entity_id: UUID,
        action: str,
        old_value: dict[str, Any] | None = None,
        new_value: dict[str, Any] | None = None,
        commit: bool = True,
    ) -> AuditLog:
        log = AuditLog(
            family_id=family_id,
            member_id=member_id,
            entity_type=entity_type,
            entity_id=entity_id,
            action=action,
            old_value=old_value,
            new_value=new_value,
        )
        self._db.add(log)
        if commit:
            await self._db.commit()
            await self._db.refresh(log)
        else:
            await self._db.flush()
        return log

    async def list_logs(
        self,
        family_id: UUID,
        page: int = 1,
        limit: int = 20,
        entity_type: str | None = None,
        action: str | None = None,
        member_id: UUID | None = None,
    ) -> tuple[list[AuditLog], int]:
        filters = [AuditLog.family_id == family_id]

        if entity_type is not None:
            filters.append(AuditLog.entity_type == entity_type)
        if action is not None:
            filters.append(AuditLog.action == action)
        if member_id is not None:
            filters.append(AuditLog.member_id == member_id)

        count_stmt = select(func.count(AuditLog.id)).where(*filters)
        total = int((await self._db.execute(count_stmt)).scalar_one())

        offset = (page - 1) * limit
        stmt = (
            select(AuditLog)
            .where(*filters)
            .order_by(AuditLog.created_at.desc())
            .offset(offset)
            .limit(limit)
        )
        items = list((await self._db.execute(stmt)).scalars().all())
        return items, total
