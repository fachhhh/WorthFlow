from fastapi.testclient import TestClient

from app.core.config import Settings
from app.main import create_app


def _make_settings(**overrides) -> Settings:
    defaults = {
        "database_url": "postgresql://postgres:postgres@localhost:5432/test",
        "cors_origins": "http://localhost:3000,https://admin.worthflow.app",
        "rate_limit_enabled": True,
        "rate_limit_default_per_minute": 3,
        "rate_limit_ocr_per_minute": 2,
        "rate_limit_email_sync_per_minute": 1,
    }
    defaults.update(overrides)
    return Settings(_env_file=None, **defaults)


def test_security_headers_and_cors_are_applied() -> None:
    app = create_app(app_settings=_make_settings())
    with TestClient(app) as client:
        resp = client.get(
            "/api/v1/admin/health",
            headers={"Origin": "http://localhost:3000"},
        )

    assert resp.status_code == 200
    assert resp.headers["x-content-type-options"] == "nosniff"
    assert resp.headers["x-frame-options"] == "DENY"
    assert resp.headers["referrer-policy"] == "strict-origin-when-cross-origin"
    assert resp.headers["access-control-allow-origin"] == "http://localhost:3000"


def test_rate_limit_enforces_bucket_limits_and_exempts_health() -> None:
    app = create_app(app_settings=_make_settings())
    with TestClient(app) as client:
        # Health check is exempt even beyond default_limit=3
        for _ in range(5):
            assert client.get("/api/v1/admin/health").status_code == 200

        # Default bucket allows 3 requests, 4th returns 429 RATE_LIMIT_EXCEEDED
        for _ in range(3):
            r = client.get("/api/v1/admin/version")
            assert r.status_code == 200
            assert r.headers["x-ratelimit-limit"] == "3"

        blocked = client.get("/api/v1/admin/version")
        assert blocked.status_code == 429
        assert blocked.headers["retry-after"] == "60"
        body = blocked.json()
        assert body["success"] is False
        assert body["error"]["code"] == "RATE_LIMIT_EXCEEDED"
