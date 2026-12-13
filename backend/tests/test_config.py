import pytest
from pydantic import ValidationError

from app.core.config import Settings


@pytest.mark.parametrize(
    "database_url",
    [
        "postgresql://user:pass@localhost:5432/worthflow",
        "postgresql+psycopg://user:pass@localhost:5432/worthflow",
    ],
)
def test_settings_accepts_valid_postgresql_urls(database_url: str) -> None:
    cfg = Settings(_env_file=None, database_url=database_url)
    assert cfg.database_url == database_url


@pytest.mark.parametrize(
    "invalid_url",
    [
        "",
        "sqlite:///./test.db",
        "mysql://user:pass@localhost:3306/worthflow",
    ],
)
def test_settings_rejects_invalid_database_urls(invalid_url: str) -> None:
    with pytest.raises(ValidationError):
        Settings(_env_file=None, database_url=invalid_url)
