from fastapi import APIRouter

from app.api.v1.admin import router as admin_router
from app.api.v1.assets import router as assets_router
from app.api.v1.auth import router as auth_router
from app.api.v1.categories import router as categories_router
from app.api.v1.drafts import router as drafts_router
from app.api.v1.email import router as email_router
from app.api.v1.export import router as export_router
from app.api.v1.family import router as family_router
from app.api.v1.health import router as health_router
from app.api.v1.receipts import router as receipts_router
from app.api.v1.transactions import router as transactions_router


router = APIRouter()
router.include_router(health_router)
router.include_router(admin_router)
router.include_router(assets_router)
router.include_router(auth_router)
router.include_router(family_router)
router.include_router(categories_router)
router.include_router(drafts_router)
router.include_router(email_router)
router.include_router(export_router)
router.include_router(receipts_router)
router.include_router(transactions_router)




