from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import require_family_roles
from app.database import get_db
from app.models.enums import DraftStatus, FamilyRole
from app.models.family_member import FamilyMember
from app.repositories.asset_repository import AssetRepository
from app.repositories.email_repository import EmailRepository
from app.repositories.family_repository import FamilyRepository
from app.repositories.ocr_repository import DraftRepository
from app.repositories.transaction_repository import TransactionRepository
from app.schemas.audit_log import AuditLogRead
from app.schemas.export import AdminOverviewRead, AppVersionRead
from app.schemas.response import ApiResponse, PaginatedData, PaginationMeta
from app.services.audit_log_service import AuditLogService


router = APIRouter(
    prefix="/admin",
    tags=["Admin"],
)


@router.get("/version", response_model=ApiResponse[AppVersionRead])
async def get_version(request: Request) -> ApiResponse[AppVersionRead]:
    app_env = getattr(request.app.state.settings, "app_env", "development")
    return ApiResponse(
        data=AppVersionRead(version=request.app.version, environment=app_env)
    )


@router.get("/overview", response_model=ApiResponse[AdminOverviewRead])
async def get_admin_overview(
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[AdminOverviewRead]:
    members = await FamilyRepository(db).list_active_members(
        membership.family_id
    )
    _txs, total_txs = await TransactionRepository(db).list_filtered(
        family_id=membership.family_id,
        page=1,
        limit=1,
    )
    assets = await AssetRepository(db).list_active(membership.family_id)
    pending_drafts = await DraftRepository(db).list_in_family(
        family_id=membership.family_id,
        status=DraftStatus.PENDING_REVIEW,
    )
    email_accounts = await EmailRepository(db).list_accounts(
        membership.family_id
    )
    recent_logs, _ = await AuditLogService(db).list_logs(
        membership=membership,
        page=1,
        limit=10,
    )

    return ApiResponse(
        data=AdminOverviewRead(
            active_members=len(members),
            active_transactions=total_txs,
            active_assets=len(assets),
            pending_drafts=len(pending_drafts),
            connected_email_accounts=len(email_accounts),
            recent_audit_logs=[
                AuditLogRead.model_validate(item) for item in recent_logs
            ],
        )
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
