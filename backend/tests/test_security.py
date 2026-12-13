from datetime import timedelta
from uuid import uuid4

import jwt
import pytest

from app.core.exceptions import AppException
from app.core.security import verify_supabase_jwt
from tests.conftest import TEST_JWT_SECRET, create_test_jwt


def test_verify_supabase_jwt_succeeds_with_valid_token() -> None:
    auth_uid = uuid4()
    token = create_test_jwt(auth_user_id=auth_uid, email="User@Example.COM")

    payload = verify_supabase_jwt(token, TEST_JWT_SECRET)

    assert payload.auth_user_id == auth_uid
    assert payload.email == "user@example.com"


def test_verify_supabase_jwt_rejects_expired_token() -> None:
    token = create_test_jwt(expires_delta=timedelta(seconds=-10))

    with pytest.raises(AppException) as exc_info:
        verify_supabase_jwt(token, TEST_JWT_SECRET)

    assert exc_info.value.status_code == 401
    assert exc_info.value.code == "INVALID_TOKEN"


def test_verify_supabase_jwt_rejects_invalid_signature() -> None:
    token = create_test_jwt(secret="wrong-secret-key-for-testing-123456")

    with pytest.raises(AppException) as exc_info:
        verify_supabase_jwt(token, TEST_JWT_SECRET)

    assert exc_info.value.status_code == 401
    assert exc_info.value.code == "INVALID_TOKEN"


def test_verify_supabase_jwt_rejects_non_uuid_subject() -> None:
    token = jwt.encode(
        {"sub": "not-a-uuid", "email": "user@example.com"},
        TEST_JWT_SECRET,
        algorithm="HS256",
    )

    with pytest.raises(AppException) as exc_info:
        verify_supabase_jwt(token, TEST_JWT_SECRET)

    assert exc_info.value.status_code == 401
    assert exc_info.value.code == "INVALID_TOKEN"


def test_verify_supabase_jwt_fails_when_secret_missing() -> None:
    token = create_test_jwt()

    with pytest.raises(AppException) as exc_info:
        verify_supabase_jwt(token, "")

    assert exc_info.value.status_code == 500
    assert exc_info.value.code == "AUTH_MISCONFIGURED"
