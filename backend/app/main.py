from fastapi import FastAPI

from app.api.router import api_router
from app.config import settings


app = FastAPI(
    title="WorthFlow API",
    version="0.1.0",
)

app.state.settings = settings

app.include_router(api_router, prefix="/api")
