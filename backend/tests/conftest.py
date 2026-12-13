import asyncio
import os
from collections.abc import AsyncGenerator, Generator
from datetime import UTC, datetime, timedelta
from uuid import UUID, uuid4

import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.pool import StaticPool

os.environ.setdefault(
    "DATABASE_URL",
    "postgresql://postgres:postgres@localhost:5432/worthflow_test",
)

from app import models  # noqa: F401, E402
from app.database import Base, get_db  # noqa: E402
from app.main import create_app  # noqa: E402


TEST_JWT_SECRET = "test-supabase-jwt-secret-key-32-bytes"


def create_test_jwt(
    auth_user_id: UUID | None = None,
    email: str = "owner@worthflow.test",
    secret: str = TEST_JWT_SECRET,
    expires_delta: timedelta = timedelta(hours=1),
) -> str:
    now = datetime.now(UTC)
    payload = {
        "sub": str(auth_user_id or uuid4()),
        "email": email,
        "aud": "authenticated",
        "iat": int(now.timestamp()),
        "exp": int((now + expires_delta).timestamp()),
    }
    return jwt.encode(payload, secret, algorithm="HS256")


def auth_headers(
    auth_user_id: UUID | None = None,
    email: str = "owner@worthflow.test",
    secret: str = TEST_JWT_SECRET,
    expires_delta: timedelta = timedelta(hours=1),
) -> dict[str, str]:
    token = create_test_jwt(
        auth_user_id=auth_user_id,
        email=email,
        secret=secret,
        expires_delta=expires_delta,
    )
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def client() -> Generator[TestClient, None, None]:
    test_engine = create_async_engine(
        "sqlite+aiosqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    session_factory = async_sessionmaker(
        bind=test_engine,
        class_=AsyncSession,
        expire_on_commit=False,
    )

    async def _init_db() -> None:
        async with test_engine.begin() as conn:
            await conn.run_sync(Base.metadata.create_all)

    async def _drop_db() -> None:
        async with test_engine.begin() as conn:
            await conn.run_sync(Base.metadata.drop_all)
        await test_engine.dispose()

    asyncio.run(_init_db())

    app = create_app()
    app.state.settings = app.state.settings.model_copy(
        update={
            "jwt_secret": TEST_JWT_SECRET,
            "gemini_api_key": "",
        }
    )

    async def _override_get_db() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db] = _override_get_db

    with TestClient(app) as test_client:
        yield test_client

    asyncio.run(_drop_db())
