from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def test_audit_logs_require_owner_role_and_enforce_family_isolation(
    client: TestClient,
) -> None:
    owner_a = auth_headers(auth_user_id=uuid4(), email="audit-a@wf.test")
    owner_b = auth_headers(auth_user_id=uuid4(), email="audit-b@wf.test")
    parent_a = auth_headers(auth_user_id=uuid4(), email="audit-parent@wf.test")

    parent_uid = client.get("/api/v1/auth/me", headers=parent_a).json()["data"][
        "id"
    ]

    client.post(
        "/api/v1/family",
        headers=owner_a,
        json={
            "name": "Audit Family A",
            "currency_code": "IDR",
            "owner_display_name": "Owner A",
        },
    )
    client.post(
        "/api/v1/family",
        headers=owner_b,
        json={
            "name": "Audit Family B",
            "currency_code": "IDR",
            "owner_display_name": "Owner B",
        },
    )
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Parent A", "role": "parent", "user_id": parent_uid},
    )

    # Create category in Family A (generates audit log)
    client.post(
        "/api/v1/categories",
        headers=owner_a,
        json={"name": "Utilities", "type": "expense"},
    )

    # Parent cannot access /admin/audit-logs -> 403 ACCESS_DENIED
    parent_resp = client.get("/api/v1/admin/audit-logs", headers=parent_a)
    assert parent_resp.status_code == 403
    assert parent_resp.json()["error"]["code"] == "ACCESS_DENIED"

    # Owner A sees their family's audit log
    owner_a_logs = client.get(
        "/api/v1/admin/audit-logs?action=CATEGORY_CREATED",
        headers=owner_a,
    )
    assert owner_a_logs.status_code == 200
    assert owner_a_logs.json()["data"]["pagination"]["total"] == 1

    # Owner B sees 0 logs from Family A
    owner_b_logs = client.get("/api/v1/admin/audit-logs", headers=owner_b)
    assert owner_b_logs.status_code == 200
    assert owner_b_logs.json()["data"]["pagination"]["total"] == 0
