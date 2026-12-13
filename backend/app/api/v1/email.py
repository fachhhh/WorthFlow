from uuid import UUID

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import require_family_roles
from app.database import get_db
from app.models.enums import FamilyRole
from app.models.family_member import FamilyMember
from app.schemas.email import (
    EmailAccountCreate,
    EmailAccountRead,
    EmailMessageRead,
    EmailSyncRequest,
    EmailSyncResponse,
)
from app.schemas.ocr import TransactionDraftRead
from app.schemas.response import ApiResponse
from app.services.email_service import EmailIngestionService


router = APIRouter(
    prefix="/email",
    tags=["Email Ingestion"],
)


@router.get("/accounts", response_model=ApiResponse[list[EmailAccountRead]])
async def list_email_accounts(
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[EmailAccountRead]]:
    accounts = await EmailIngestionService(db).list_accounts(membership)
    return ApiResponse(
        data=[EmailAccountRead.model_validate(item) for item in accounts]
    )


@router.post(
    "/accounts",
    response_model=ApiResponse[EmailAccountRead],
    status_code=status.HTTP_201_CREATED,
)
async def add_email_account(
    payload: EmailAccountCreate,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[EmailAccountRead]:
    account = await EmailIngestionService(db).add_account(membership, payload)
    return ApiResponse(data=EmailAccountRead.model_validate(account))


@router.delete(
    "/accounts/{account_id}",
    response_model=ApiResponse[EmailAccountRead],
)
async def delete_email_account(
    account_id: UUID,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[EmailAccountRead]:
    account = await EmailIngestionService(db).delete_account(
        membership,
        account_id,
    )
    return ApiResponse(
        data=EmailAccountRead.model_validate(account),
        message="Email account disconnected.",
    )


@router.post("/sync", response_model=ApiResponse[EmailSyncResponse])
async def sync_email_messages(
    payload: EmailSyncRequest,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[EmailSyncResponse]:
    parsed, ignored, duplicates, drafts = await EmailIngestionService(
        db
    ).sync_messages(membership, payload)
    return ApiResponse(
        data=EmailSyncResponse(
            email_account_id=payload.email_account_id,
            parsed_count=parsed,
            ignored_count=ignored,
            skipped_duplicates=duplicates,
            created_drafts=[
                TransactionDraftRead.model_validate(d) for d in drafts
            ],
        )
    )


@router.get("/messages", response_model=ApiResponse[list[EmailMessageRead]])
async def list_email_messages(
    email_account_id: UUID | None = Query(default=None),
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[list[EmailMessageRead]]:
    messages = await EmailIngestionService(db).list_messages(
        membership,
        email_account_id=email_account_id,
    )
    return ApiResponse(
        data=[EmailMessageRead.model_validate(item) for item in messages]
    )


@router.get(
    "/messages/{message_id}",
    response_model=ApiResponse[EmailMessageRead],
)
async def get_email_message(
    message_id: UUID,
    membership: FamilyMember = Depends(
        require_family_roles(FamilyRole.OWNER, FamilyRole.PARENT)
    ),
    db: AsyncSession = Depends(get_db),
) -> ApiResponse[EmailMessageRead]:
    message = await EmailIngestionService(db).get_message(
        membership,
        message_id,
    )
    return ApiResponse(data=EmailMessageRead.model_validate(message))
