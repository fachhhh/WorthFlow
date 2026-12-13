from uuid import UUID

from fastapi import APIRouter, Depends, Request, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import (
    get_current_membership,
    require_family_roles,
)
from app.database import get_db
from app.models.enums import FamilyRole
from app.models.family_member import FamilyMember
from app.schemas.ocr import (
    OCRJobRead,
    ReceiptExtractRequest,
    ReceiptExtractResponse,
    ReceiptRead,
    TransactionDraftRead,
)
from app.schemas.response import ApiResponse
from app.services.ocr_extractor import GeminiReceiptExtractor, ReceiptExtractor
from app.services.ocr_service import OCRService


router = APIRouter(
    prefix="/receipts",
    tags=["Receipts & OCR"],
)


def get_receipt_extractor(request: Request) -> ReceiptExtractor:
    api_key = getattr(request.app.state.settings, "gemini_api_key", "")
    return GeminiReceiptExtractor(api_key=api_key)


@router.post(
    "/extract",
    response_model=ApiResponse[ReceiptExtractResponse],
    status_code=status.HTTP_201_CREATED,
)
async def extract_receipt(
    payload: ReceiptExtractRequest,
    membership: FamilyMember = Depends(
        require_family_roles(
            FamilyRole.OWNER,
            FamilyRole.PARENT,
            FamilyRole.CHILD,
        )
    ),
    db: AsyncSession = Depends(get_db),
    extractor: ReceiptExtractor = Depends(get_receipt_extractor),
) -> ApiResponse[ReceiptExtractResponse]:
    receipt, job, draft = await OCRService(db, extractor).extract_receipt(
        membership=membership,
        payload=payload,
    )
    return ApiResponse(
        data=ReceiptExtractResponse(
            receipt=ReceiptRead.model_validate(receipt),
            job=OCRJobRead.model_validate(job),
            draft=TransactionDraftRead.model_validate(draft),
        )
    )


@router.get("/jobs/{job_id}", response_model=ApiResponse[OCRJobRead])
async def get_ocr_job(
    job_id: UUID,
    membership: FamilyMember = Depends(get_current_membership),
    db: AsyncSession = Depends(get_db),
    extractor: ReceiptExtractor = Depends(get_receipt_extractor),
) -> ApiResponse[OCRJobRead]:
    job = await OCRService(db, extractor).get_job(membership, job_id)
    return ApiResponse(data=OCRJobRead.model_validate(job))
