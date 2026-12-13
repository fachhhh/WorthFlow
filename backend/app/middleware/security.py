import time
from collections import defaultdict, deque

from fastapi import Request, Response, status
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint

from app.schemas.response import ErrorDetail, ErrorResponse


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    async def dispatch(
        self,
        request: Request,
        call_next: RequestResponseEndpoint,
    ) -> Response:
        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
        response.headers["Permissions-Policy"] = (
            "camera=(), microphone=(), geolocation=()"
        )
        return response


class RateLimitMiddleware(BaseHTTPMiddleware):
    """In-memory sliding-window rate limiter aligned with 14-api-spec.md."""

    def __init__(
        self,
        app,
        *,
        enabled: bool = True,
        default_limit: int = 120,
        ocr_limit: int = 10,
        email_sync_limit: int = 5,
        window_seconds: int = 60,
    ) -> None:
        super().__init__(app)
        self._enabled = enabled
        self._default_limit = default_limit
        self._ocr_limit = ocr_limit
        self._email_sync_limit = email_sync_limit
        self._window_seconds = window_seconds
        self._hits: dict[tuple[str, str], deque[float]] = defaultdict(deque)

    def _resolve_bucket_and_limit(self, path: str) -> tuple[str, int] | None:
        if path == "/api/v1/admin/health":
            return None
        if path.startswith("/api/v1/receipts/extract"):
            return "ocr", self._ocr_limit
        if path.startswith("/api/v1/email/sync"):
            return "email_sync", self._email_sync_limit
        if path.startswith("/api/"):
            return "default", self._default_limit
        return None

    async def dispatch(
        self,
        request: Request,
        call_next: RequestResponseEndpoint,
    ) -> Response:
        if not self._enabled:
            return await call_next(request)

        resolved = self._resolve_bucket_and_limit(request.url.path)
        if resolved is None:
            return await call_next(request)

        bucket, limit = resolved
        client_host = request.client.host if request.client else "unknown"
        key = (client_host, bucket)
        now = time.monotonic()
        cutoff = now - self._window_seconds

        timestamps = self._hits[key]
        while timestamps and timestamps[0] <= cutoff:
            timestamps.popleft()

        if len(timestamps) >= limit:
            payload = ErrorResponse(
                error=ErrorDetail(
                    code="RATE_LIMIT_EXCEEDED",
                    message="Too many requests. Please retry later.",
                )
            )
            return JSONResponse(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                content=payload.model_dump(),
                headers={"Retry-After": str(self._window_seconds)},
            )

        timestamps.append(now)
        response = await call_next(request)
        response.headers["X-RateLimit-Limit"] = str(limit)
        response.headers["X-RateLimit-Remaining"] = str(
            max(0, limit - len(timestamps))
        )
        return response
