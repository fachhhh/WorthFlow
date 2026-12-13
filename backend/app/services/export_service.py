import csv
import io
from datetime import UTC, datetime
from typing import Protocol

from openpyxl import Workbook
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.family_member import FamilyMember
from app.repositories.asset_repository import AssetRepository
from app.repositories.transaction_repository import TransactionRepository
from app.schemas.export import (
    GoogleSheetsSyncRequest,
    GoogleSheetsSyncResponse,
)
from app.services.audit_log_service import AuditLogService


class GoogleSheetsExporter(Protocol):
    async def push_snapshot(
        self,
        *,
        spreadsheet_id: str,
        sheet_prefix: str,
        transaction_rows: list[list[str]],
        asset_rows: list[list[str]],
    ) -> str: ...


class DefaultGoogleSheetsExporter:
    """Adapter for pushing family finance snapshots to Google Sheets."""

    async def push_snapshot(
        self,
        *,
        spreadsheet_id: str,
        sheet_prefix: str,
        transaction_rows: list[list[str]],
        asset_rows: list[list[str]],
    ) -> str:
        # Prepared payload ready for Google Sheets API OAuth/service-account push.
        _ = (spreadsheet_id, sheet_prefix, transaction_rows, asset_rows)
        return "prepared_snapshot"


class ExportService:
    def __init__(
        self,
        db: AsyncSession,
        sheets_exporter: GoogleSheetsExporter,
    ) -> None:
        self._db = db
        self._tx_repo = TransactionRepository(db)
        self._asset_repo = AssetRepository(db)
        self._audit = AuditLogService(db)
        self._sheets_exporter = sheets_exporter

    async def export_transactions_csv(self, membership: FamilyMember) -> str:
        transactions, _ = await self._tx_repo.list_filtered(
            family_id=membership.family_id,
            page=1,
            limit=5000,
        )
        buffer = io.StringIO()
        writer = csv.writer(buffer)
        writer.writerow(
            [
                "id",
                "transaction_date",
                "type",
                "source",
                "amount",
                "merchant",
                "description",
            ]
        )
        for tx in transactions:
            writer.writerow(
                [
                    str(tx.id),
                    tx.transaction_date.isoformat(),
                    tx.transaction_type.value,
                    tx.source.value,
                    str(tx.amount),
                    tx.merchant or "",
                    tx.description or "",
                ]
            )

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="export",
            entity_id=membership.family_id,
            action="EXPORT_GENERATED",
            new_value={"format": "csv", "dataset": "transactions", "rows": len(transactions)},
            commit=True,
        )
        return buffer.getvalue()

    async def export_assets_csv(self, membership: FamilyMember) -> str:
        assets = await self._asset_repo.list_active(
            family_id=membership.family_id
        )
        buffer = io.StringIO()
        writer = csv.writer(buffer)
        writer.writerow(
            [
                "id",
                "name",
                "asset_type",
                "institution",
                "current_balance",
                "currency_code",
            ]
        )
        for asset in assets:
            writer.writerow(
                [
                    str(asset.id),
                    asset.name,
                    asset.asset_type.value,
                    asset.institution or "",
                    str(asset.current_balance),
                    asset.currency_code,
                ]
            )

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="export",
            entity_id=membership.family_id,
            action="EXPORT_GENERATED",
            new_value={"format": "csv", "dataset": "assets", "rows": len(assets)},
            commit=True,
        )
        return buffer.getvalue()

    async def export_transactions_xlsx(self, membership: FamilyMember) -> bytes:
        transactions, _ = await self._tx_repo.list_filtered(
            family_id=membership.family_id,
            page=1,
            limit=5000,
        )
        assets = await self._asset_repo.list_active(
            family_id=membership.family_id
        )

        wb = Workbook()
        tx_sheet = wb.active
        tx_sheet.title = "Transactions"
        tx_sheet.append(
            [
                "ID",
                "Date",
                "Type",
                "Source",
                "Amount",
                "Merchant",
                "Description",
            ]
        )
        for tx in transactions:
            tx_sheet.append(
                [
                    str(tx.id),
                    tx.transaction_date.isoformat(),
                    tx.transaction_type.value,
                    tx.source.value,
                    float(tx.amount),
                    tx.merchant or "",
                    tx.description or "",
                ]
            )

        asset_sheet = wb.create_sheet(title="Assets")
        asset_sheet.append(
            [
                "ID",
                "Name",
                "Type",
                "Institution",
                "Current Balance",
                "Currency",
            ]
        )
        for asset in assets:
            asset_sheet.append(
                [
                    str(asset.id),
                    asset.name,
                    asset.asset_type.value,
                    asset.institution or "",
                    float(asset.current_balance),
                    asset.currency_code,
                ]
            )

        output = io.BytesIO()
        wb.save(output)

        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="export",
            entity_id=membership.family_id,
            action="EXPORT_GENERATED",
            new_value={
                "format": "xlsx",
                "transactions": len(transactions),
                "assets": len(assets),
            },
            commit=True,
        )
        return output.getvalue()

    async def sync_google_sheets(
        self,
        membership: FamilyMember,
        payload: GoogleSheetsSyncRequest,
    ) -> GoogleSheetsSyncResponse:
        transactions, _ = await self._tx_repo.list_filtered(
            family_id=membership.family_id,
            page=1,
            limit=5000,
        )
        assets = await self._asset_repo.list_active(
            family_id=membership.family_id
        )

        tx_rows = [
            [
                str(tx.id),
                tx.transaction_date.isoformat(),
                tx.transaction_type.value,
                str(tx.amount),
                tx.merchant or "",
            ]
            for tx in transactions
        ]
        asset_rows = [
            [
                str(a.id),
                a.name,
                a.asset_type.value,
                str(a.current_balance),
                a.currency_code,
            ]
            for a in assets
        ]

        mode = await self._sheets_exporter.push_snapshot(
            spreadsheet_id=payload.spreadsheet_id,
            sheet_prefix=payload.sheet_prefix,
            transaction_rows=tx_rows,
            asset_rows=asset_rows,
        )

        synced_at = datetime.now(UTC)
        await self._audit.record(
            family_id=membership.family_id,
            member_id=membership.id,
            entity_type="export",
            entity_id=membership.family_id,
            action="SHEETS_SYNCED",
            new_value={
                "spreadsheet_id": payload.spreadsheet_id,
                "transactions_pushed": len(tx_rows),
                "assets_pushed": len(asset_rows),
                "mode": mode,
            },
            commit=True,
        )

        return GoogleSheetsSyncResponse(
            spreadsheet_id=payload.spreadsheet_id,
            transactions_pushed=len(tx_rows),
            assets_pushed=len(asset_rows),
            synced_at=synced_at,
            mode=mode,
        )
