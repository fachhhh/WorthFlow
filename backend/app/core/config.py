from functools import lru_cache
from pathlib import Path

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


ENV_FILE = Path(__file__).resolve().parents[2] / ".env"


class Settings(BaseSettings):
    app_env: str = "development"
    database_url: str
    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_service_role_key: str = ""
    gemini_api_key: str = ""
    jwt_secret: str = ""
    log_level: str = "INFO"
    api_port: int = 8000
    sync_interval: int = 300

    model_config = SettingsConfigDict(
        env_file=ENV_FILE,
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    @field_validator("database_url")
    @classmethod
    def validate_database_url(cls, value: str) -> str:
        if not value.startswith(
            (
                "postgresql://",
                "postgresql+psycopg://",
            )
        ):
            raise ValueError(
                "DATABASE_URL must use postgresql:// "
                "or postgresql+psycopg://."
            )

        return value


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
