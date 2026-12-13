from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def _setup_family(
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


def test_category_crud_filters_and_audit_logging(client: TestClient) -> None:
    owner_headers = _setup_family(client, "cat-owner@wf.test", "Family Cat")

    # Create expense and income categories
    food_resp = client.post(
        "/api/v1/categories",
        headers=owner_headers,
        json={
            "name": "Food & Dining",
            "type": "expense",
            "icon": "restaurant",
            "color": "#FF6B6B",
        },
    )
    assert food_resp.status_code == 201
    food = food_resp.json()["data"]
    assert food["name"] == "Food & Dining"
    assert food["type"] == "expense"

    salary_resp = client.post(
        "/api/v1/categories",
        headers=owner_headers,
        json={"name": "Monthly Salary", "type": "income"},
    )
    assert salary_resp.status_code == 201

    # Filter by type and search
    expense_list = client.get(
        "/api/v1/categories?type=expense",
        headers=owner_headers,
    )
    assert expense_list.status_code == 200
    assert len(expense_list.json()["data"]) == 1
    assert expense_list.json()["data"][0]["id"] == food["id"]

    search_list = client.get(
        "/api/v1/categories?search=salary",
        headers=owner_headers,
    )
    assert search_list.status_code == 200
    assert len(search_list.json()["data"]) == 1

    # Update category
    patch_resp = client.patch(
        f"/api/v1/categories/{food['id']}",
        headers=owner_headers,
        json={"name": "Groceries", "color": "#4ECDC4"},
    )
    assert patch_resp.status_code == 200
    assert patch_resp.json()["data"]["name"] == "Groceries"

    # Archive category
    delete_resp = client.delete(
        f"/api/v1/categories/{food['id']}",
        headers=owner_headers,
    )
    assert delete_resp.status_code == 200
    assert delete_resp.json()["data"]["is_archived"] is True

    # Archived category is hidden from list
    after_list = client.get("/api/v1/categories", headers=owner_headers)
    assert len(after_list.json()["data"]) == 1

    # Audit logs recorded create, update, archive
    logs_resp = client.get(
        "/api/v1/admin/audit-logs?entity_type=category",
        headers=owner_headers,
    )
    assert logs_resp.status_code == 200
    actions = {item["action"] for item in logs_resp.json()["data"]["items"]}
    assert {
        "CATEGORY_CREATED",
        "CATEGORY_UPDATED",
        "CATEGORY_ARCHIVED",
    }.issubset(actions)


def test_category_rbac_and_family_isolation(client: TestClient) -> None:
    owner_a = _setup_family(client, "owner-a@wf.test", "Family A")
    owner_b = _setup_family(client, "owner-b@wf.test", "Family B")

    child_headers = auth_headers(auth_user_id=uuid4(), email="child-a@wf.test")
    child_user_id = client.get(
        "/api/v1/auth/me",
        headers=child_headers,
    ).json()["data"]["id"]

    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={
            "display_name": "Anak",
            "role": "child",
            "user_id": child_user_id,
        },
    )

    cat_a = client.post(
        "/api/v1/categories",
        headers=owner_a,
        json={"name": "Transport", "type": "expense"},
    ).json()["data"]

    # Child can read, cannot create/update/archive
    assert client.get("/api/v1/categories", headers=child_headers).status_code == 200
    assert (
        client.post(
            "/api/v1/categories",
            headers=child_headers,
            json={"name": "Games", "type": "expense"},
        ).status_code
        == 403
    )

    # Owner B cannot update or archive Family A's category
    cross_patch = client.patch(
        f"/api/v1/categories/{cat_a['id']}",
        headers=owner_b,
        json={"name": "Stolen"},
    )
    assert cross_patch.status_code == 404
