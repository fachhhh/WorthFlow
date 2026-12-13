from uuid import UUID

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import (
    get_current_membership,
    require_family_roles,
)
from app.database import get_db
from app.models.enums import DraftStatus, FamilyRole, TransactionSource
from app.models.family_member import FamilyMember
from app.schemas.ocr import (
    DraftApproveRequest,
    DraftApproveResponse,
    DraftUpdateRequest,
    TransactionDraftRead,
)
from app.schemas.response import ApiResponse
from app.schemas.transaction import TransactionRead
from app.services.ocr_service import DraftService


router = APIRouter(
    prefix="/drafts",
    tags=["Transaction Drafts"],
)


@router.get("", response_model=ApiResponse[list[TransactionDraftRead]])
async def list_drafts(
    status: DraftStatus | None = Query(default=None),
    source_type: TransactionSource | None = Query(default=None),
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[TransactionDraftRead]]:
    drafts = await DraftService(db).list_drafts(
        membership=membership,
        status_filter=status,
        source_type=source_type,
    )
    return ApiResponse(
        data=[TransactionDraftRead.model_validate(item) for item in drafts]
    )


@router.get("/{draft_id}", response_model=ApiResponse[TransactionDraftRead])
async def get_draft(
    draft_id: UUID,
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionDraftRead]:
    draft = await DraftService(db).get_draft(membership, draft_id)
    return ApiResponse(data=TransactionDraftRead.model_validate(draft))


@router.patch("/{draft_id}", response_model=ApiResponse[TransactionDraftRead])
async def update_draft(
    draft_id: UUID,
    payload: DraftUpdateRequest,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionDraftRead]:
    draft = await DraftService(db).update_draft(membership, draft_id, payload)
    return ApiResponse(data=TransactionDraftRead.model_validate(draft))


@router.post(
    "/{draft_id}/approve",
    response_model=ApiResponse[DraftApproveResponse],
)
async def approve_draft(
    draft_id: UUID,
    payload: DraftApproveRequest,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[DraftApproveResponse]:
    draft, tx = await DraftService(db).approve_draft(
        membership=membership,
        draft_id=draft_id,
        payload=payload,
    )
    return ApiResponse(
        data=DraftApproveResponse(
            draft=TransactionDraftRead.model_validate(draft),
            transaction=TransactionRead.model_validate(tx),
        ),
        message="Draft approved and saved as transaction.",
    )


@router.post(
    "/{draft_id}/reject",
    response_model=ApiResponse[TransactionDraftRead],
)
async def reject_draft(
    draft_id: UUID,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[TransactionDraftRead]:
    draft = await DraftService(db).reject_draft(membership, draft_id)
    return ApiResponse(
        data=TransactionDraftRead.model_validate(draft),
        message="Draft rejected.",
    )
