from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict

from app.models.enums import FamilyRole, UserStatus


class ActiveMembershipRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    family_id: UUID
    display_name: str
    role: FamilyRole
    joined_at: datetime


class AuthMeResponse(BaseModel):
    id: UUID
    auth_user_id: UUID
    email: str
    status: UserStatus
    active_membership: ActiveMembershipRead | None = None
    created_at: datetime


class LogoutResponse(BaseModel):
    logged_out: bool = True
