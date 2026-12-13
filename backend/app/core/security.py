from dataclasses import dataclass
from functools import lru_cache
from uuid import UUID

import jwt
from fastapi import status
from jwt import ExpiredSignatureError, InvalidTokenError, PyJWKClient

from app.core.exceptions import AppException


ASYMMETRIC_ALGORITHMS = {"ES256", "RS256"}


@dataclass(frozen=True)
class TokenPayload:
    auth_user_id: UUID
    email: str


@lru_cache(maxsize=8)
def _get_jwk_client(jwks_url: str) -> PyJWKClient:
    return PyJWKClient(jwks_url, cache_keys=True)


def verify_supabase_jwt(
    token: str,
    secret: str,
    supabase_url: str = "",
) -> TokenPayload:
    try:
        header = jwt.get_unverified_header(token)
    except InvalidTokenError as exc:
        raise AppException(
            code="INVALID_TOKEN",
            message="Invalid authentication token.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        ) from exc

    alg = str(header.get("alg", ""))

    if alg == "HS256":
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
    elif alg in ASYMMETRIC_ALGORITHMS:
        clean_url = supabase_url.strip().rstrip("/")
        if not clean_url:
            raise AppException(
                code="AUTH_MISCONFIGURED",
                message="SUPABASE_URL is required for asymmetric JWT verification.",
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
        jwks_url = f"{clean_url}/auth/v1/.well-known/jwks.json"
        try:
            signing_key = _get_jwk_client(jwks_url).get_signing_key_from_jwt(
                token
            )
            decoded = jwt.decode(
                token,
                signing_key.key,
                algorithms=[alg],
                options={"verify_aud": False},
            )
        except ExpiredSignatureError as exc:
            raise AppException(
                code="INVALID_TOKEN",
                message="Authentication token has expired.",
                status_code=status.HTTP_401_UNAUTHORIZED,
            ) from exc
        except Exception as exc:
            raise AppException(
                code="INVALID_TOKEN",
                message="Invalid authentication token.",
                status_code=status.HTTP_401_UNAUTHORIZED,
            ) from exc
    else:
        raise AppException(
            code="INVALID_TOKEN",
            message="Unsupported JWT signing algorithm.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        )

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
