import re
from dataclasses import dataclass
from datetime import UTC, datetime
from decimal import Decimal, InvalidOperation


@dataclass(frozen=True)
class ParsedBankTransaction:
    merchant: str
    amount: Decimal
    transaction_date: datetime
    description: str


_INDONESIAN_MONTHS: dict[str, int] = {
    "jan": 1,
    "januari": 1,
    "feb": 2,
    "februari": 2,
    "mar": 3,
    "maret": 3,
    "apr": 4,
    "april": 4,
    "mei": 5,
    "may": 5,
    "jun": 6,
    "juni": 6,
    "jul": 7,
    "juli": 7,
    "agu": 8,
    "agt": 8,
    "agustus": 8,
    "aug": 8,
    "sep": 9,
    "sept": 9,
    "september": 9,
    "okt": 10,
    "oktober": 10,
    "oct": 10,
    "nov": 11,
    "november": 11,
    "des": 12,
    "desember": 12,
    "dec": 12,
}

_FAILED_KEYWORDS = (
    "belum berhasil",
    "transaksi gagal",
    "top-up gagal",
    "pembayaran gagal",
    "dibatalkan",
)

_TOTAL_AMOUNT_REGEX = re.compile(
    r"Total\s*[:\t ]+(?:IDR|Rp\.?)\s*([\d.,]+)",
    re.IGNORECASE,
)
_GENERIC_AMOUNT_REGEX = re.compile(
    r"(?:IDR|Rp\.?)\s*([\d.,]+)",
    re.IGNORECASE,
)
_MERCHANT_REGEX = re.compile(
    r"(?:Merchant|Nama\s+merchant|Penerima|Kepada|Tujuan)\s*[:\-\t]+\s*([^\n\r]+)",
    re.IGNORECASE,
)
_TOPUP_TARGET_REGEX = re.compile(
    r"top-up\s+([A-Za-z0-9 _-]+?)(?:\.|,|\n|$)",
    re.IGNORECASE,
)
_REF_ID_REGEX = re.compile(
    r"Ref\s*ID\s*[:\t ]+([A-Za-z0-9\-]+)",
    re.IGNORECASE,
)
_ISO_DATE_REGEX = re.compile(r"(\d{4}-\d{2}-\d{2})")
_DMY_DATE_REGEX = re.compile(r"(\d{2})/(\d{2})/(\d{4})")
_ID_DATE_REGEX = re.compile(
    r"(\d{1,2})\s+([A-Za-z]{3,10})\s+(\d{4})",
    re.IGNORECASE,
)


def _parse_amount(raw: str) -> Decimal:
    cleaned = raw.strip().rstrip(".")
    if "." in cleaned and "," in cleaned:
        cleaned = cleaned.replace(".", "").replace(",", ".")
    elif cleaned.count(".") >= 1 and len(cleaned.split(".")[-1]) == 3:
        cleaned = cleaned.replace(".", "")
    elif cleaned.count(",") >= 1 and len(cleaned.split(",")[-1]) == 3:
        cleaned = cleaned.replace(",", "")
    else:
        cleaned = cleaned.replace(",", ".")

    try:
        value = Decimal(cleaned)
    except InvalidOperation:
        return Decimal("0.00")
    return value.quantize(Decimal("0.01")) if value > 0 else Decimal("0.00")


def _parse_date(body: str, fallback: datetime) -> datetime:
    iso_match = _ISO_DATE_REGEX.search(body)
    if iso_match:
        return datetime.fromisoformat(iso_match.group(1)).replace(tzinfo=UTC)

    dmy_match = _DMY_DATE_REGEX.search(body)
    if dmy_match:
        day, month, year = (
            int(dmy_match.group(1)),
            int(dmy_match.group(2)),
            int(dmy_match.group(3)),
        )
        return datetime(year, month, day, tzinfo=UTC)

    id_match = _ID_DATE_REGEX.search(body)
    if id_match:
        day = int(id_match.group(1))
        month_name = id_match.group(2).lower()
        year = int(id_match.group(3))
        month = _INDONESIAN_MONTHS.get(month_name)
        if month is not None:
            return datetime(year, month, day, tzinfo=UTC)

    return fallback


def _is_failed_transaction(subject: str, body: str) -> bool:
    combined = f"{subject}\n{body}".lower()
    return any(keyword in combined for keyword in _FAILED_KEYWORDS)


class WondrBNIEmailParser:
    """Parser for wondr by BNI transaction and top-up notification emails."""

    def supports(self, sender: str, subject: str, body: str) -> bool:
        haystack = f"{sender} {subject} {body}".lower()
        return (
            "bni.co.id" in haystack
            or "wondr" in haystack
            or "bank negara indonesia" in haystack
        )

    def parse(
        self,
        *,
        sender: str,
        subject: str,
        body: str,
        received_at: datetime,
    ) -> ParsedBankTransaction | None:
        if not self.supports(sender, subject, body):
            return None

        if _is_failed_transaction(subject, body):
            return None

        amount_match = _TOTAL_AMOUNT_REGEX.search(body) or _GENERIC_AMOUNT_REGEX.search(
            body
        )
        if not amount_match:
            return None

        amount = _parse_amount(amount_match.group(1))
        if amount <= 0:
            return None

        merchant_match = _MERCHANT_REGEX.search(body)
        if merchant_match:
            merchant = merchant_match.group(1).strip()[:160]
        else:
            topup_match = _TOPUP_TARGET_REGEX.search(body)
            if topup_match:
                merchant = f"Top-up {topup_match.group(1).strip()}"[:160]
            else:
                merchant = subject.strip()[:160]

        tx_date = _parse_date(body, received_at)
        ref_match = _REF_ID_REGEX.search(body)
        ref_suffix = f" (Ref: {ref_match.group(1)})" if ref_match else ""

        return ParsedBankTransaction(
            merchant=merchant,
            amount=amount,
            transaction_date=tx_date,
            description=f"wondr by BNI • {subject.strip()[:140]}{ref_suffix}",
        )


class BCABankEmailParser:
    """Parser for BCA transaction notification emails."""

    def supports(self, sender: str, subject: str, body: str) -> bool:
        haystack = f"{sender} {subject}".lower()
        return "bca.co.id" in haystack or "bca" in haystack

    def parse(
        self,
        *,
        sender: str,
        subject: str,
        body: str,
        received_at: datetime,
    ) -> ParsedBankTransaction | None:
        if not self.supports(sender, subject, body):
            return None

        if _is_failed_transaction(subject, body):
            return None

        amount_match = _GENERIC_AMOUNT_REGEX.search(body)
        if not amount_match:
            return None

        amount = _parse_amount(amount_match.group(1))
        if amount <= 0:
            return None

        merchant_match = _MERCHANT_REGEX.search(body)
        merchant = (
            merchant_match.group(1).strip()[:160]
            if merchant_match
            else subject.strip()[:160]
        )

        tx_date = _parse_date(body, received_at)

        return ParsedBankTransaction(
            merchant=merchant,
            amount=amount,
            transaction_date=tx_date,
            description=f"BCA Email: {subject.strip()[:200]}",
        )


class CompositeBankEmailParser:
    """Tries supported bank parsers (wondr by BNI, BCA) in order."""

    def __init__(self) -> None:
        self._parsers = (WondrBNIEmailParser(), BCABankEmailParser())

    def parse(
        self,
        *,
        sender: str,
        subject: str,
        body: str,
        received_at: datetime,
    ) -> ParsedBankTransaction | None:
        for parser in self._parsers:
            result = parser.parse(
                sender=sender,
                subject=subject,
                body=body,
                received_at=received_at,
            )
            if result is not None:
                return result
        return None
