from fastapi import FastAPI

from app.api.router import api_router
from app.core.config import settings
from app.core.exceptions import register_exception_handlers


def create_app() -> FastAPI:
    app = FastAPI(
        title="WorthFlow API",
        version="0.1.0",
    )

    app.state.settings = settings
    register_exception_handlers(app)
    app.include_router(api_router, prefix="/api")

    return app


app = create_app()

