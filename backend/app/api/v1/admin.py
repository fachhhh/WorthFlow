from uuid import UUID

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import require_family_roles
from app.database import get_db
from app.models.enums import FamilyRole
from app.models.family_member import FamilyMember
from app.schemas.audit_log import AuditLogRead
from app.schemas.response import ApiResponse, PaginatedData, PaginationMeta
from app.services.audit_log_service import AuditLogService


router = APIRouter(
    prefix="/admin",
    tags=["Admin"],
)


@router.get("/audit-logs", response_model=ApiResponse[PaginatedData[AuditLogRead]])
async def list_audit_logs(
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=20, ge=1, le=100),
    entity_type: str | None = Query(default=None, max_length=64),
    action: str | None = Query(default=None, max_length=64),
    member_id: UUID | None = Query(default=None),
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[PaginatedData[AuditLogRead]]:
    items, total = await AuditLogService(db).list_logs(
        membership=membership,
        page=page,
        limit=limit,
        entity_type=entity_type,
        action=action,
        member_id=member_id,
    )
    return ApiResponse(
        data=PaginatedData(
            items=[AuditLogRead.model_validate(item) for item in items],
            pagination=PaginationMeta.build(page=page, limit=limit, total=total),
        )
    )
