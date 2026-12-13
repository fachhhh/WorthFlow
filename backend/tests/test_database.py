import inspect

import pytest

from app.database import AsyncSessionLocal, Base, _build_database_url, get_db


def test_build_database_url_converts_postgresql_scheme() -> None:
    raw = "postgresql://user:pass@localhost:5432/worthflow"
    assert (
        _build_database_url(raw)
        == "postgresql+psycopg://user:pass@localhost:5432/worthflow"
    )


def test_build_database_url_preserves_psycopg_scheme() -> None:
    raw = "postgresql+psycopg://user:pass@localhost:5432/worthflow"
    assert _build_database_url(raw) == raw


def test_build_database_url_rejects_non_postgresql() -> None:
    with pytest.raises(ValueError, match="PostgreSQL"):
        _build_database_url("sqlite:///./local.db")


def test_database_primitives_are_configured() -> None:
    assert Base is not None
    assert AsyncSessionLocal is not None
    assert inspect.isasyncgenfunction(get_db)
