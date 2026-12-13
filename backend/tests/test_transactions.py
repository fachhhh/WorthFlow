from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def _setup_workspace(
    client: TestClient,
    email: str = "tx-owner@wf.test",
) -> tuple[dict[str, str], dict[str, object]]:
    headers = auth_headers(auth_user_id=uuid4(), email=email)
    client.post(
        "/api/v1/family",
        headers=headers,
        json={
            "name": "Family Tx",
            "currency_code": "IDR",
            "owner_display_name": "Ayah",
        },
    )
    cat_resp = client.post(
        "/api/v1/categories",
        headers=headers,
        json={"name": "Food", "type": "expense"},
    )
    return headers, cat_resp.json()["data"]


def test_transaction_crud_validation_and_soft_delete(
    client: TestClient,
) -> None:
    owner_headers, category = _setup_workspace(client)
    asset_id = str(uuid4())

    # Invalid amount <= 0 rejected with 422 VALIDATION_ERROR
    bad_amount = client.post(
        "/api/v1/transactions",
        headers=owner_headers,
        json={
            "category_id": category["id"],
            "amount": "0",
            "transaction_date": "2026-12-10T12:00:00Z",
        },
    )
    assert bad_amount.status_code == 422
    assert bad_amount.json()["error"]["code"] == "VALIDATION_ERROR"

    # Create transaction (defaults transaction_type from category)
    create_resp = client.post(
        "/api/v1/transactions",
        headers=owner_headers,
        json={
            "category_id": category["id"],
            "amount": "125500.50",
            "source_asset_id": asset_id,
            "transaction_date": "2026-12-10T12:30:00Z",
            "merchant": "Warung Padang",
            "description": "Family lunch",
        },
    )
    assert create_resp.status_code == 201
    tx = create_resp.json()["data"]
    assert tx["transaction_type"] == "expense"
    assert tx["source"] == "manual"
    assert tx["amount"] == "125500.50"
    assert tx["merchant"] == "Warung Padang"

    # Get transaction detail
    detail_resp = client.get(
        f"/api/v1/transactions/{tx['id']}",
        headers=owner_headers,
    )
    assert detail_resp.status_code == 200
    assert detail_resp.json()["data"]["id"] == tx["id"]

    # Update transaction
    patch_resp = client.patch(
        f"/api/v1/transactions/{tx['id']}",
        headers=owner_headers,
        json={"amount": "150000.00", "description": "Family lunch + drinks"},
    )
    assert patch_resp.status_code == 200
    assert patch_resp.json()["data"]["amount"] == "150000.00"
    assert patch_resp.json()["data"]["description"] == "Family lunch + drinks"

    # Soft delete transaction
    delete_resp = client.delete(
        f"/api/v1/transactions/{tx['id']}",
        headers=owner_headers,
    )
    assert delete_resp.status_code == 200
    assert delete_resp.json()["data"]["is_archived"] is True

    # Soft-deleted transaction returns 404 TRANSACTION_NOT_FOUND
    missing_resp = client.get(
        f"/api/v1/transactions/{tx['id']}",
        headers=owner_headers,
    )
    assert missing_resp.status_code == 404
    assert missing_resp.json()["error"]["code"] == "TRANSACTION_NOT_FOUND"

    # Verify audit trail has CREATED, UPDATED (with old/new), ARCHIVED
    logs = client.get(
        "/api/v1/admin/audit-logs?entity_type=transaction",
        headers=owner_headers,
    ).json()["data"]["items"]
    by_action = {log["action"]: log for log in logs}
    assert set(by_action.keys()) == {
        "TRANSACTION_CREATED",
        "TRANSACTION_UPDATED",
        "TRANSACTION_ARCHIVED",
    }
    assert by_action["TRANSACTION_UPDATED"]["old_value"]["amount"] == "125500.50"
    assert by_action["TRANSACTION_UPDATED"]["new_value"]["amount"] == "150000.00"
    assert by_action["TRANSACTION_ARCHIVED"]["new_value"]["is_archived"] is True


def test_transaction_filtering_pagination_and_sorting(
    client: TestClient,
) -> None:
    owner_headers, food_cat = _setup_workspace(client, "tx-filter@wf.test")
    income_cat = client.post(
        "/api/v1/categories",
        headers=owner_headers,
        json={"name": "Salary", "type": "income"},
    ).json()["data"]
    wallet_asset = str(uuid4())

    samples = [
        {
            "category_id": food_cat["id"],
            "amount": "50000.00",
            "source_asset_id": wallet_asset,
            "transaction_date": "2026-12-01T10:00:00Z",
            "merchant": "Coffee Shop",
            "description": "Morning coffee",
        },
        {
            "category_id": food_cat["id"],
            "amount": "200000.00",
            "transaction_date": "2026-12-05T19:00:00Z",
            "merchant": "Supermarket",
            "description": "Weekly groceries",
        },
        {
            "category_id": income_cat["id"],
            "amount": "5000000.00",
            "destination_asset_id": wallet_asset,
            "transaction_date": "2026-12-10T09:00:00Z",
            "merchant": "Employer",
            "description": "December payroll",
        },
    ]
    for item in samples:
        assert (
            client.post(
                "/api/v1/transactions",
                headers=owner_headers,
                json=item,
            ).status_code
            == 201
        )

    # Pagination + sort by amount ascending
    page1 = client.get(
        "/api/v1/transactions?page=1&limit=2&sort=amount&order=asc",
        headers=owner_headers,
    )
    assert page1.status_code == 200
    data1 = page1.json()["data"]
    assert data1["pagination"] == {
        "page": 1,
        "limit": 2,
        "total": 3,
        "total_pages": 2,
    }
    assert [tx["amount"] for tx in data1["items"]] == ["50000.00", "200000.00"]

    # Filter by category
    by_cat = client.get(
        f"/api/v1/transactions?category={income_cat['id']}",
        headers=owner_headers,
    ).json()["data"]
    assert by_cat["pagination"]["total"] == 1
    assert by_cat["items"][0]["merchant"] == "Employer"

    # Filter by asset matches both source_asset_id and destination_asset_id
    by_asset = client.get(
        f"/api/v1/transactions?asset={wallet_asset}",
        headers=owner_headers,
    ).json()["data"]
    assert by_asset["pagination"]["total"] == 2

    # Filter by search and date range
    by_search = client.get(
        "/api/v1/transactions?search=groceries&start_date=2026-12-02T00:00:00Z&end_date=2026-12-06T00:00:00Z",
        headers=owner_headers,
    ).json()["data"]
    assert by_search["pagination"]["total"] == 1
    assert by_search["items"][0]["merchant"] == "Supermarket"


def test_transaction_rbac_and_family_isolation(client: TestClient) -> None:
    owner_a, cat_a = _setup_workspace(client, "tx-owner-a@wf.test")
    owner_b, _cat_b = _setup_workspace(client, "tx-owner-b@wf.test")

    child_headers = auth_headers(auth_user_id=uuid4(), email="tx-child@wf.test")
    child_uid = client.get("/api/v1/auth/me", headers=child_headers).json()[
        "data"
    ]["id"]
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Anak", "role": "child", "user_id": child_uid},
    )

    viewer_headers = auth_headers(
        auth_user_id=uuid4(), email="tx-viewer@wf.test"
    )
    viewer_uid = client.get("/api/v1/auth/me", headers=viewer_headers).json()[
        "data"
    ]["id"]
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Viewer", "role": "viewer", "user_id": viewer_uid},
    )

    # Child can create transaction
    child_tx = client.post(
        "/api/v1/transactions",
        headers=child_headers,
        json={
            "category_id": cat_a["id"],
            "amount": "25000.00",
            "transaction_date": "2026-12-11T08:00:00Z",
            "description": "Jajan sekolah",
        },
    )
    assert child_tx.status_code == 201
    tx_id = child_tx.json()["data"]["id"]

    # Child cannot update or delete transaction
    assert (
        client.patch(
            f"/api/v1/transactions/{tx_id}",
            headers=child_headers,
            json={"amount": "30000.00"},
        ).status_code
        == 403
    )
    assert (
        client.delete(
            f"/api/v1/transactions/{tx_id}",
            headers=child_headers,
        ).status_code
        == 403
    )

    # Viewer can read, cannot create
    assert (
        client.get("/api/v1/transactions", headers=viewer_headers).status_code
        == 200
    )
    assert (
        client.post(
            "/api/v1/transactions",
            headers=viewer_headers,
            json={
                "category_id": cat_a["id"],
                "amount": "10000.00",
                "transaction_date": "2026-12-11T09:00:00Z",
            },
        ).status_code
        == 403
    )

    # Owner B cannot access Family A's transaction or use Family A's category
    assert (
        client.get(
            f"/api/v1/transactions/{tx_id}",
            headers=owner_b,
        ).status_code
        == 404
    )
    assert (
        client.post(
            "/api/v1/transactions",
            headers=owner_b,
            json={
                "category_id": cat_a["id"],
                "amount": "10000.00",
                "transaction_date": "2026-12-11T09:00:00Z",
            },
        ).status_code
        == 404
    )
