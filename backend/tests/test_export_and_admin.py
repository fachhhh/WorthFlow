import io
from uuid import uuid4

from fastapi.testclient import TestClient
from openpyxl import load_workbook

from tests.conftest import auth_headers


def _setup_populated_family(client: TestClient) -> dict[str, str]:
    headers = auth_headers(auth_user_id=uuid4(), email="export-owner@wf.test")
    client.post(
        "/api/v1/family",
        headers=headers,
        json={
            "name": "Family Export",
            "currency_code": "IDR",
            "owner_display_name": "Ayah",
        },
    )
    cat = client.post(
        "/api/v1/categories",
        headers=headers,
        json={"name": "Food", "type": "expense"},
    ).json()["data"]
    client.post(
        "/api/v1/transactions",
        headers=headers,
        json={
            "category_id": cat["id"],
            "amount": "85000.00",
            "transaction_date": "2026-12-13T08:00:00Z",
            "merchant": "Bakmi GM",
            "description": "Lunch",
        },
    )
    client.post(
        "/api/v1/assets",
        headers=headers,
        json={
            "name": "BCA Tabungan",
            "asset_type": "bank",
            "institution": "BCA",
            "initial_balance": "50000000.00",
        },
    )
    return headers


def test_export_csv_xlsx_google_sheets_and_admin_overview(
    client: TestClient,
) -> None:
    owner_headers = _setup_populated_family(client)

    # 1. Transactions CSV
    tx_csv = client.get(
        "/api/v1/export/transactions.csv",
        headers=owner_headers,
    )
    assert tx_csv.status_code == 200
    assert "text/csv" in tx_csv.headers["content-type"]
    assert "Bakmi GM" in tx_csv.text
    assert "85000.00" in tx_csv.text

    # 2. Assets CSV
    assets_csv = client.get("/api/v1/export/assets.csv", headers=owner_headers)
    assert assets_csv.status_code == 200
    assert "BCA Tabungan" in assets_csv.text
    assert "50000000.00" in assets_csv.text

    # 3. Excel .xlsx workbook (2 sheets: Transactions & Assets)
    xlsx_resp = client.get(
        "/api/v1/export/transactions.xlsx",
        headers=owner_headers,
    )
    assert xlsx_resp.status_code == 200
    wb = load_workbook(io.BytesIO(xlsx_resp.content))
    assert wb.sheetnames == ["Transactions", "Assets"]
    assert wb["Transactions"].max_row == 2
    assert wb["Assets"].max_row == 2

    # 4. Google Sheets Sync
    sheets_resp = client.post(
        "/api/v1/export/google-sheets",
        headers=owner_headers,
        json={"spreadsheet_id": "sheet-abc-123", "sheet_prefix": "WorthFlow"},
    )
    assert sheets_resp.status_code == 200
    sheets_data = sheets_resp.json()["data"]
    assert sheets_data["spreadsheet_id"] == "sheet-abc-123"
    assert sheets_data["transactions_pushed"] == 1
    assert sheets_data["assets_pushed"] == 1

    # 5. Admin Version & Overview
    ver_resp = client.get("/api/v1/admin/version")
    assert ver_resp.status_code == 200
    assert ver_resp.json()["data"]["version"] == "0.1.0"

    overview_resp = client.get("/api/v1/admin/overview", headers=owner_headers)
    assert overview_resp.status_code == 200
    ov = overview_resp.json()["data"]
    assert ov["active_members"] == 1
    assert ov["active_transactions"] == 1
    assert ov["active_assets"] == 1
    assert ov["pending_drafts"] == 0
    assert len(ov["recent_audit_logs"]) >= 4

    actions = {log["action"] for log in ov["recent_audit_logs"]}
    assert {"EXPORT_GENERATED", "SHEETS_SYNCED"}.issubset(actions)


def test_export_and_admin_overview_are_owner_only(client: TestClient) -> None:
    owner_headers = _setup_populated_family(client)
    parent_headers = auth_headers(
        auth_user_id=uuid4(), email="export-parent@wf.test"
    )
    parent_uid = client.get("/api/v1/auth/me", headers=parent_headers).json()[
        "data"
    ]["id"]
    client.post(
        "/api/v1/family/members",
        headers=owner_headers,
        json={"display_name": "Ibu", "role": "parent", "user_id": parent_uid},
    )

    assert (
        client.get(
            "/api/v1/export/transactions.csv",
            headers=parent_headers,
        ).status_code
        == 403
    )
    assert (
        client.post(
            "/api/v1/export/google-sheets",
            headers=parent_headers,
            json={"spreadsheet_id": "sheet-123"},
        ).status_code
        == 403
    )
    assert (
        client.get("/api/v1/admin/overview", headers=parent_headers).status_code
        == 403
    )
