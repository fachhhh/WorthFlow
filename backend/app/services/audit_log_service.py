from typing import Any
from uuid import UUID

from sqlalchemy.ext.asyncio import AsyncSession

from app.models.audit_log import AuditLog
from app.models.family_member import FamilyMember
from app.repositories.audit_log_repository import AuditLogRepository


class AuditLogService:
    def __init__(self, db: AsyncSession) -> None:
        self._repo = AuditLogRepository(db)

    async def record(
        self,
        family_id: UUID,
        member_id: UUID | None,
        entity_type: str,
        entity_id: UUID,
        action: str,
        old_value: dict[str, Any] | None = None,
        new_value: dict[str, Any] | None = None,
        commit: bool = False,
    ) -> AuditLog:
        return await self._repo.create(
            family_id=family_id,
            member_id=member_id,
            entity_type=entity_type,
            entity_id=entity_id,
            action=action,
            old_value=old_value,
            new_value=new_value,
            commit=commit,
        )

    async def list_logs(
        self,
        membership: FamilyMember,
        page: int = 1,
        limit: int = 20,
        entity_type: str | None = None,
        action: str | None = None,
        member_id: UUID | None = None,
    ) -> tuple[list[AuditLog], int]:
        return await self._repo.list_logs(
            family_id=membership.family_id,
            page=page,
            limit=limit,
            entity_type=entity_type,
            action=action,
            member_id=member_id,
        )
