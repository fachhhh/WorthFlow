from fastapi import APIRouter, Depends
from fastapi.responses import Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import require_family_roles
from app.database import get_db
from app.models.enums import FamilyRole
from app.models.family_member import FamilyMember
from app.schemas.export import (
    GoogleSheetsSyncRequest,
    GoogleSheetsSyncResponse,
)
from app.schemas.response import ApiResponse
from app.services.export_service import (
    DefaultGoogleSheetsExporter,
    ExportService,
    GoogleSheetsExporter,
)


router = APIRouter(
    prefix="/export",
    tags=["Export & Sheets"],
)


def get_google_sheets_exporter() -> GoogleSheetsExporter:
    return DefaultGoogleSheetsExporter()


@router.get("/transactions.csv")
async def export_transactions_csv(
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
    exporter: GoogleSheetsExporter = Depends(get_google_sheets_exporter),
) -> Response:
    csv_text = await ExportService(db, exporter).export_transactions_csv(
        membership
    )
    return Response(
        content=csv_text,
        media_type="text/csv; charset=utf-8",
        headers={
            "Content-Disposition": (
                'attachment; filename="worthflow-transactions.csv"'
            )
        },
    )


@router.get("/assets.csv")
async def export_assets_csv(
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
    exporter: GoogleSheetsExporter = Depends(get_google_sheets_exporter),
) -> Response:
    csv_text = await ExportService(db, exporter).export_assets_csv(membership)
    return Response(
        content=csv_text,
        media_type="text/csv; charset=utf-8",
        headers={
            "Content-Disposition": (
                'attachment; filename="worthflow-assets.csv"'
            )
        },
    )


@router.get("/transactions.xlsx")
async def export_transactions_xlsx(
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
    exporter: GoogleSheetsExporter = Depends(get_google_sheets_exporter),
) -> Response:
    xlsx_bytes = await ExportService(db, exporter).export_transactions_xlsx(
        membership
    )
    return Response(
        content=xlsx_bytes,
        media_type=(
            "application/vnd.openxmlformats-officedocument"
            ".spreadsheetml.sheet"
        ),
        headers={
            "Content-Disposition": (
                'attachment; filename="worthflow-report.xlsx"'
            )
        },
    )


@router.post(
    "/google-sheets",
    response_model=ApiResponse[GoogleSheetsSyncResponse],
)
async def sync_google_sheets(
    payload: GoogleSheetsSyncRequest,
    membership: FamilyMember = Depends(require_family_roles(FamilyRole.OWNER)),
    db: AsyncSession = Depends(get_db),
    exporter: GoogleSheetsExporter = Depends(get_google_sheets_exporter),
) -> ApiResponse[GoogleSheetsSyncResponse]:
    result = await ExportService(db, exporter).sync_google_sheets(
        membership,
        payload,
    )
    return ApiResponse(
        data=result,
        message="Google Sheets snapshot synced.",
    )
