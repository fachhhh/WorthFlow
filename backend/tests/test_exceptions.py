from fastapi.testclient import TestClient

from app.core.exceptions import AppException
from app.main import create_app


def test_app_exception_returns_standard_error_envelope() -> None:
    app = create_app()

    @app.get("/api/v1/_test/app-error")
    async def trigger_app_error() -> None:
        raise AppException(
            code="VALIDATION_ERROR",
            message="Amount must be greater than zero.",
            status_code=422,
        )

    with TestClient(app) as client:
        response = client.get("/api/v1/_test/app-error")

    assert response.status_code == 422
    assert response.json() == {
        "success": False,
        "error": {
            "code": "VALIDATION_ERROR",
            "message": "Amount must be greater than zero.",
        },
    }


def test_request_validation_error_returns_standard_error_envelope() -> None:
    app = create_app()

    @app.get("/api/v1/_test/items/{item_id}")
    async def get_item(item_id: int) -> dict[str, int]:
        return {"item_id": item_id}

    with TestClient(app) as client:
        response = client.get("/api/v1/_test/items/not-an-int")

    assert response.status_code == 422
    body = response.json()
    assert body["success"] is False
    assert body["error"]["code"] == "VALIDATION_ERROR"
    assert isinstance(body["error"]["message"], str)
    assert len(body["error"]["message"]) > 0
