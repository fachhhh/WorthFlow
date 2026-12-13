from enum import Enum


class UserStatus(str, Enum):
    ACTIVE = "active"
    INACTIVE = "inactive"
    INVITED = "invited"


class FamilyRole(str, Enum):
    OWNER = "owner"
    PARENT = "parent"
    CHILD = "child"
    VIEWER = "viewer"
