from fastapi import APIRouter

from app.schemas.response import ApiResponse, HealthData


router = APIRouter(
    prefix="/admin",
    tags=["Health"],
)


@router.get("/health", response_model=ApiResponse[HealthData])
async def health_check() -> ApiResponse[HealthData]:
    return ApiResponse(data=HealthData(status="healthy"))
