from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def test_get_family_returns_404_when_user_has_no_family(
    client: TestClient,
) -> None:
    headers = auth_headers()
    response = client.get("/api/v1/family", headers=headers)

    assert response.status_code == 404
    assert response.json()["error"]["code"] == "RESOURCE_NOT_FOUND"


def test_create_get_and_update_family_lifecycle(client: TestClient) -> None:
    owner_headers = auth_headers(email="owner@worthflow.test")

    create_resp = client.post(
        "/api/v1/family",
        headers=owner_headers,
        json={
            "name": "Keluarga Fachri",
            "currency_code": "idr",
            "owner_display_name": "Ayah",
        },
    )
    assert create_resp.status_code == 201
    family = create_resp.json()["data"]
    assert family["name"] == "Keluarga Fachri"
    assert family["currency_code"] == "IDR"

    # Creating a second family for the same user is rejected in MVP
    duplicate_resp = client.post(
        "/api/v1/family",
        headers=owner_headers,
        json={
            "name": "Keluarga Kedua",
            "currency_code": "USD",
            "owner_display_name": "Ayah",
        },
    )
    assert duplicate_resp.status_code == 409
    assert duplicate_resp.json()["error"]["code"] == "VALIDATION_ERROR"

    # /auth/me now exposes active_membership
    me_resp = client.get("/api/v1/auth/me", headers=owner_headers)
    assert me_resp.status_code == 200
    membership = me_resp.json()["data"]["active_membership"]
    assert membership["family_id"] == family["id"]
    assert membership["role"] == "owner"
    assert membership["display_name"] == "Ayah"

    # GET /family returns active family
    get_resp = client.get("/api/v1/family", headers=owner_headers)
    assert get_resp.status_code == 200
    assert get_resp.json()["data"]["id"] == family["id"]

    # PATCH /family updates details
    patch_resp = client.patch(
        "/api/v1/family",
        headers=owner_headers,
        json={"name": "Keluarga Besar Fachri", "currency_code": "usd"},
    )
    assert patch_resp.status_code == 200
    assert patch_resp.json()["data"]["name"] == "Keluarga Besar Fachri"
    assert patch_resp.json()["data"]["currency_code"] == "USD"


def test_family_members_crud_rbac_and_isolation(client: TestClient) -> None:
    owner_headers = auth_headers(auth_user_id=uuid4(), email="ayah@wf.test")
    parent_headers = auth_headers(auth_user_id=uuid4(), email="ibu@wf.test")
    other_owner_headers = auth_headers(
        auth_user_id=uuid4(), email="other@wf.test"
    )

    # Provision parent user first so we have their user_id
    parent_me = client.get("/api/v1/auth/me", headers=parent_headers)
    parent_user_id = parent_me.json()["data"]["id"]

    # Owner creates Family A
    client.post(
        "/api/v1/family",
        headers=owner_headers,
        json={
            "name": "Family A",
            "currency_code": "IDR",
            "owner_display_name": "Ayah",
        },
    )

    # Other owner creates Family B
    client.post(
        "/api/v1/family",
        headers=other_owner_headers,
        json={
            "name": "Family B",
            "currency_code": "IDR",
            "owner_display_name": "Budi",
        },
    )

    # Add member WITHOUT login account (e.g. child)
    child_resp = client.post(
        "/api/v1/family/members",
        headers=owner_headers,
        json={"display_name": "Adik", "role": "child"},
    )
    assert child_resp.status_code == 201
    child_member = child_resp.json()["data"]
    assert child_member["user_id"] is None
    assert child_member["role"] == "child"

    # Add member WITH login account (parent)
    parent_resp = client.post(
        "/api/v1/family/members",
        headers=owner_headers,
        json={
            "display_name": "Ibu",
            "role": "parent",
            "user_id": parent_user_id,
        },
    )
    assert parent_resp.status_code == 201
    parent_member = parent_resp.json()["data"]
    assert parent_member["user_id"] == parent_user_id

    # List members returns 3 active members
    list_resp = client.get("/api/v1/family/members", headers=parent_headers)
    assert list_resp.status_code == 200
    assert len(list_resp.json()["data"]) == 3

    # RBAC: parent cannot update family or add members
    forbidden_family = client.patch(
        "/api/v1/family",
        headers=parent_headers,
        json={"name": "Unauthorized Rename"},
    )
    assert forbidden_family.status_code == 403
    assert forbidden_family.json()["error"]["code"] == "ACCESS_DENIED"

    forbidden_add = client.post(
        "/api/v1/family/members",
        headers=parent_headers,
        json={"display_name": "Tamu", "role": "viewer"},
    )
    assert forbidden_add.status_code == 403
    assert forbidden_add.json()["error"]["code"] == "ACCESS_DENIED"

    # Isolation: Owner of Family B cannot modify or archive Family A's member
    cross_family_patch = client.patch(
        f"/api/v1/family/members/{child_member['id']}",
        headers=other_owner_headers,
        json={"display_name": "Hacked"},
    )
    assert cross_family_patch.status_code == 404
    assert cross_family_patch.json()["error"]["code"] == "RESOURCE_NOT_FOUND"

    # Owner updates child member
    update_child = client.patch(
        f"/api/v1/family/members/{child_member['id']}",
        headers=owner_headers,
        json={"display_name": "Adik SD", "role": "viewer"},
    )
    assert update_child.status_code == 200
    assert update_child.json()["data"]["display_name"] == "Adik SD"
    assert update_child.json()["data"]["role"] == "viewer"

    # Owner cannot demote or archive the last active owner
    owner_me = client.get("/api/v1/auth/me", headers=owner_headers)
    owner_member_id = owner_me.json()["data"]["active_membership"]["id"]

    demote_last_owner = client.patch(
        f"/api/v1/family/members/{owner_member_id}",
        headers=owner_headers,
        json={"role": "parent"},
    )
    assert demote_last_owner.status_code == 400
    assert demote_last_owner.json()["error"]["code"] == "VALIDATION_ERROR"

    archive_last_owner = client.delete(
        f"/api/v1/family/members/{owner_member_id}",
        headers=owner_headers,
    )
    assert archive_last_owner.status_code == 400
    assert archive_last_owner.json()["error"]["code"] == "VALIDATION_ERROR"

    # Owner archives child member -> excluded from active list
    archive_child = client.delete(
        f"/api/v1/family/members/{child_member['id']}",
        headers=owner_headers,
    )
    assert archive_child.status_code == 200
    assert archive_child.json()["data"]["is_archived"] is True

    after_list = client.get("/api/v1/family/members", headers=owner_headers)
    assert after_list.status_code == 200
    assert len(after_list.json()["data"]) == 2
