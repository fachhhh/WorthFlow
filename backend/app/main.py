from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.router import api_router
from app.core.config import Settings, settings
from app.core.exceptions import register_exception_handlers
from app.middleware.security import (
    RateLimitMiddleware,
    SecurityHeadersMiddleware,
)


def create_app(app_settings: Settings | None = None) -> FastAPI:
    active_settings = app_settings or settings

    app = FastAPI(
        title="WorthFlow API",
        version="0.1.0",
    )

    app.state.settings = active_settings

    app.add_middleware(
        CORSMiddleware,
        allow_origins=active_settings.parsed_cors_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type"],
    )
    app.add_middleware(
        RateLimitMiddleware,
        enabled=active_settings.rate_limit_enabled,
        default_limit=active_settings.rate_limit_default_per_minute,
        ocr_limit=active_settings.rate_limit_ocr_per_minute,
        email_sync_limit=active_settings.rate_limit_email_sync_per_minute,
    )
    app.add_middleware(SecurityHeadersMiddleware)

    register_exception_handlers(app)
    app.include_router(api_router, prefix="/api")

    return app


app = create_app()


