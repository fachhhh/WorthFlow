from datetime import datetime

from pydantic import BaseModel, Field, field_validator

from app.schemas.audit_log import AuditLogRead


class GoogleSheetsSyncRequest(BaseModel):
    spreadsheet_id: str = Field(min_length=3, max_length=255)
    sheet_prefix: str = Field(default="WorthFlow", min_length=1, max_length=64)

    @field_validator("spreadsheet_id", "sheet_prefix")
    @classmethod
    def strip_text(cls, value: str) -> str:
        stripped = value.strip()
        if not stripped:
            raise ValueError("Value must not be blank.")
        return stripped


class GoogleSheetsSyncResponse(BaseModel):
    spreadsheet_id: str
    transactions_pushed: int
    assets_pushed: int
    synced_at: datetime
    mode: str


class AdminOverviewRead(BaseModel):
    active_members: int
    active_transactions: int
    active_assets: int
    pending_drafts: int
    connected_email_accounts: int
    recent_audit_logs: list[AuditLogRead]


class AppVersionRead(BaseModel):
    version: str
    environment: str
