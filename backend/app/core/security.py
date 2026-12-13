from dataclasses import dataclass
from uuid import UUID

import jwt
from fastapi import status
from jwt import ExpiredSignatureError, InvalidTokenError

from app.core.exceptions import AppException


@dataclass(frozen=True)
class TokenPayload:
    auth_user_id: UUID
    email: str


def verify_supabase_jwt(token: str, secret: str) -> TokenPayload:
    if not secret:
        raise AppException(
            code="AUTH_MISCONFIGURED",
            message="JWT verification secret is not configured.",
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        )

    try:
        decoded = jwt.decode(
            token,
            secret,
            algorithms=["HS256"],
            options={"verify_aud": False},
        )
    except ExpiredSignatureError as exc:
        raise AppException(
            code="INVALID_TOKEN",
            message="Authentication token has expired.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        ) from exc
    except InvalidTokenError as exc:
        raise AppException(
            code="INVALID_TOKEN",
            message="Invalid authentication token.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        ) from exc

    raw_sub = decoded.get("sub")
    raw_email = decoded.get("email")

    if not isinstance(raw_sub, str) or not isinstance(raw_email, str):
        raise AppException(
            code="INVALID_TOKEN",
            message="Token is missing required identity claims.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        )

    email = raw_email.strip().lower()
    if not email:
        raise AppException(
            code="INVALID_TOKEN",
            message="Token email claim must not be empty.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        )

    try:
        auth_user_id = UUID(raw_sub)
    except ValueError as exc:
        raise AppException(
            code="INVALID_TOKEN",
            message="Token subject claim must be a valid UUID.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        ) from exc

    return TokenPayload(auth_user_id=auth_user_id, email=email)
