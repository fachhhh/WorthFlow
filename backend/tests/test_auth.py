from datetime import timedelta
from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def test_auth_me_requires_bearer_token(client: TestClient) -> None:
    response = client.get("/api/v1/auth/me")

    assert response.status_code == 401
    body = response.json()
    assert body["success"] is False
    assert body["error"]["code"] == "AUTH_REQUIRED"


def test_auth_me_rejects_expired_token(client: TestClient) -> None:
    headers = auth_headers(expires_delta=timedelta(minutes=-5))
    response = client.get("/api/v1/auth/me", headers=headers)

    assert response.status_code == 401
    body = response.json()
    assert body["success"] is False
    assert body["error"]["code"] == "INVALID_TOKEN"


def test_auth_me_provisions_and_returns_user_profile(client: TestClient) -> None:
    auth_uid = uuid4()
    headers = auth_headers(auth_user_id=auth_uid, email="ayah@worthflow.test")

    first = client.get("/api/v1/auth/me", headers=headers)
    assert first.status_code == 200
    first_data = first.json()["data"]
    assert first.json()["success"] is True
    assert first_data["auth_user_id"] == str(auth_uid)
    assert first_data["email"] == "ayah@worthflow.test"
    assert first_data["status"] == "active"
    assert first_data["active_membership"] is None

    second = client.get("/api/v1/auth/me", headers=headers)
    assert second.status_code == 200
    assert second.json()["data"]["id"] == first_data["id"]


def test_auth_logout_returns_success(client: TestClient) -> None:
    headers = auth_headers()
    response = client.post("/api/v1/auth/logout", headers=headers)

    assert response.status_code == 200
    assert response.json() == {
        "success": True,
        "data": {"logged_out": True},
        "message": "Logged out successfully.",
    }
