from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def _create_family(
    client: TestClient,
    email: str,
    family_name: str,
) -> dict[str, str]:
    headers = auth_headers(auth_user_id=uuid4(), email=email)
    resp = client.post(
        "/api/v1/family",
        headers=headers,
        json={
            "name": family_name,
            "currency_code": "IDR",
            "owner_display_name": "Owner",
        },
    )
    assert resp.status_code == 201
    return headers


def test_assets_crud_valuations_net_worth_and_audit_logs(
    client: TestClient,
) -> None:
    owner_headers = _create_family(client, "asset-owner@wf.test", "Family A")

    # Create Bank asset (100M)
    bank_resp = client.post(
        "/api/v1/assets",
        headers=owner_headers,
        json={
            "name": "BCA Tabungan",
            "asset_type": "bank",
            "institution": "BCA",
            "account_number_last4": "4321",
            "initial_balance": "100000000.00",
        },
    )
    assert bank_resp.status_code == 201
    bank = bank_resp.json()["data"]
    assert bank["current_balance"] == "100000000.00"

    # Create Property asset (500M)
    prop_resp = client.post(
        "/api/v1/assets",
        headers=owner_headers,
        json={
            "name": "Rumah Utama",
            "asset_type": "property",
            "initial_balance": "500000000.00",
        },
    )
    assert prop_resp.status_code == 201
    prop = prop_resp.json()["data"]

    # Create Loan liability (150M)
    loan_resp = client.post(
        "/api/v1/assets",
        headers=owner_headers,
        json={
            "name": "KPR Rumah",
            "asset_type": "loan",
            "institution": "Mandiri",
            "initial_balance": "150000000.00",
        },
    )
    assert loan_resp.status_code == 201
    loan = loan_resp.json()["data"]

    # Summary: total_assets=600M, total_liabilities=150M, net_worth=450M
    summary = client.get("/api/v1/assets/summary", headers=owner_headers).json()[
        "data"
    ]
    assert summary["total_assets"] == "600000000.00"
    assert summary["total_liabilities"] == "150000000.00"
    assert summary["net_worth"] == "450000000.00"
    assert summary["asset_count"] == 3
    assert summary["by_type"]["bank"] == "100000000.00"
    assert summary["by_type"]["loan"] == "150000000.00"

    # Add valuation on Property (550M) -> updates current_balance + records history
    val_resp = client.post(
        f"/api/v1/assets/{prop['id']}/valuations",
        headers=owner_headers,
        json={
            "valuation_amount": "550000000.00",
            "valuation_date": "2026-12-13T00:00:00Z",
            "notes": "Annual appraisal",
        },
    )
    assert val_resp.status_code == 201

    valuations = client.get(
        f"/api/v1/assets/{prop['id']}/valuations",
        headers=owner_headers,
    ).json()["data"]
    assert len(valuations) == 1
    assert valuations[0]["valuation_amount"] == "550000000.00"

    # Net worth now 650M - 150M = 500M
    updated_summary = client.get(
        "/api/v1/assets/summary",
        headers=owner_headers,
    ).json()["data"]
    assert updated_summary["net_worth"] == "500000000.00"

    # Update & archive loan
    patch_resp = client.patch(
        f"/api/v1/assets/{loan['id']}",
        headers=owner_headers,
        json={"name": "KPR Lunas"},
    )
    assert patch_resp.status_code == 200
    assert patch_resp.json()["data"]["name"] == "KPR Lunas"

    archive_resp = client.delete(
        f"/api/v1/assets/{loan['id']}",
        headers=owner_headers,
    )
    assert archive_resp.status_code == 200
    assert archive_resp.json()["data"]["is_archived"] is True

    # Audit logs recorded all 4 asset actions
    logs = client.get(
        "/api/v1/admin/audit-logs?entity_type=asset",
        headers=owner_headers,
    ).json()["data"]["items"]
    actions = {item["action"] for item in logs}
    assert {
        "ASSET_CREATED",
        "ASSET_UPDATED",
        "ASSET_ARCHIVED",
        "ASSET_VALUATION_UPDATED",
    }.issubset(actions)


def test_assets_rbac_and_family_isolation(client: TestClient) -> None:
    owner_a = _create_family(client, "asset-a@wf.test", "Family A")
    owner_b = _create_family(client, "asset-b@wf.test", "Family B")

    parent_a = auth_headers(auth_user_id=uuid4(), email="asset-parent@wf.test")
    parent_uid = client.get("/api/v1/auth/me", headers=parent_a).json()["data"][
        "id"
    ]
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Ibu", "role": "parent", "user_id": parent_uid},
    )

    child_a = auth_headers(auth_user_id=uuid4(), email="asset-child@wf.test")
    child_uid = client.get("/api/v1/auth/me", headers=child_a).json()["data"][
        "id"
    ]
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Anak", "role": "child", "user_id": child_uid},
    )

    # Parent can create asset
    asset = client.post(
        "/api/v1/assets",
        headers=parent_a,
        json={
            "name": "Dompet Cash",
            "asset_type": "cash",
            "initial_balance": "2000000.00",
        },
    )
    assert asset.status_code == 201
    asset_id = asset.json()["data"]["id"]

    # Parent cannot delete/archive asset (Owner only)
    assert (
        client.delete(f"/api/v1/assets/{asset_id}", headers=parent_a).status_code
        == 403
    )

    # Child can read, cannot create
    assert client.get("/api/v1/assets", headers=child_a).status_code == 200
    assert (
        client.post(
            "/api/v1/assets",
            headers=child_a,
            json={"name": "Tabungan", "asset_type": "cash"},
        ).status_code
        == 403
    )

    # Owner B cannot access Family A's asset
    assert (
        client.get(f"/api/v1/assets/{asset_id}", headers=owner_b).status_code
        == 404
    )
