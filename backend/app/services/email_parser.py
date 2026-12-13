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


_BCA_AMOUNT_REGEX = re.compile(
    r"(?:IDR|Rp\.?)\s*([\d.,]+)",
    re.IGNORECASE,
)
_BCA_MERCHANT_REGEX = re.compile(
    r"(?:Merchant|Penerima|Kepada|Tujuan)\s*[:\-]\s*([^\n\r]+)",
    re.IGNORECASE,
)
_ISO_DATE_REGEX = re.compile(r"(\d{4}-\d{2}-\d{2})")
_DMY_DATE_REGEX = re.compile(r"(\d{2})/(\d{2})/(\d{4})")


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


class BCABankEmailParser:
    """MVP single-bank email parser for BCA transaction notifications."""

    def supports(self, sender: str, subject: str) -> bool:
        sender_l = sender.lower()
        subject_l = subject.lower()
        return "bca.co.id" in sender_l or "bca" in subject_l

    def parse(
        self,
        *,
        sender: str,
        subject: str,
        body: str,
        received_at: datetime,
    ) -> ParsedBankTransaction | None:
        if not self.supports(sender, subject):
            return None

        amount_match = _BCA_AMOUNT_REGEX.search(body)
        if not amount_match:
            return None

        amount = _parse_amount(amount_match.group(1))
        if amount <= 0:
            return None

        merchant_match = _BCA_MERCHANT_REGEX.search(body)
        merchant = (
            merchant_match.group(1).strip()[:160]
            if merchant_match
            else subject.strip()[:160]
        )

        tx_date = received_at
        iso_match = _ISO_DATE_REGEX.search(body)
        if iso_match:
            tx_date = datetime.fromisoformat(iso_match.group(1)).replace(
                tzinfo=UTC
            )
        else:
            dmy_match = _DMY_DATE_REGEX.search(body)
            if dmy_match:
                day, month, year = (
                    int(dmy_match.group(1)),
                    int(dmy_match.group(2)),
                    int(dmy_match.group(3)),
                )
                tx_date = datetime(year, month, day, tzinfo=UTC)

        return ParsedBankTransaction(
            merchant=merchant,
            amount=amount,
            transaction_date=tx_date,
            description=f"BCA Email: {subject.strip()[:200]}",
        )
