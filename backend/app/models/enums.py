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


class TransactionType(str, Enum):
    INCOME = "income"
    EXPENSE = "expense"
    TRANSFER = "transfer"
    ADJUSTMENT = "adjustment"


class TransactionSource(str, Enum):
    MANUAL = "manual"
    EMAIL = "email"
    OCR = "ocr"


class AssetType(str, Enum):
    CASH = "cash"
    BANK = "bank"
    EWALLET = "ewallet"
    GOLD = "gold"
    CRYPTO = "crypto"
    STOCK = "stock"
    PROPERTY = "property"
    LOAN = "loan"
