from collections.abc import Callable

from fastapi import Depends, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException
from app.core.security import TokenPayload, verify_supabase_jwt
from app.database import get_db
from app.models.enums import FamilyRole, UserStatus
from app.models.family_member import FamilyMember
from app.models.user import User
from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository


bearer_scheme = HTTPBearer(auto_error=False)


async def get_token_payload(
    request: Request,
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> TokenPayload:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise AppException(
            code="AUTH_REQUIRED",
            message="Authorization Bearer token is required.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        )

    jwt_secret = getattr(request.app.state.settings, "jwt_secret", "")
    supabase_url = getattr(request.app.state.settings, "supabase_url", "")
    return verify_supabase_jwt(
        credentials.credentials,
        jwt_secret,
        supabase_url=supabase_url,
    )


async def get_current_user(
    token_payload: TokenPayload = Depends(get_token_payload),
    db: AsyncSession = Depends(get_db),
) -> User:
    repo = UserRepository(db)
    user = await repo.get_or_create_from_auth(
        auth_user_id=token_payload.auth_user_id,
        email=token_payload.email,
    )

    if user.status == UserStatus.INACTIVE:
        raise AppException(
            code="ACCESS_DENIED",
            message="User account is inactive.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    return user


async def get_current_membership(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FamilyMember:
    repo = FamilyRepository(db)
    membership = await repo.get_active_membership_for_user(current_user.id)
    if membership is None:
        raise AppException(
            code="RESOURCE_NOT_FOUND",
            message="Active family membership not found.",
            status_code=status.HTTP_404_NOT_FOUND,
        )
    return membership


def require_family_roles(*allowed_roles: FamilyRole) -> Callable:
    async def _role_checker(
        membership: FamilyMember = Depends(get_current_membership),
    ) -> FamilyMember:
        if membership.role not in allowed_roles:
            raise AppException(
                code="ACCESS_DENIED",
                message="You do not have permission to perform this action.",
                status_code=status.HTTP_403_FORBIDDEN,
            )
        return membership

    return _role_checker
