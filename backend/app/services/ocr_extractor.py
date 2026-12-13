import json
import re
from dataclasses import dataclass
from datetime import UTC, datetime
from decimal import Decimal, InvalidOperation
from typing import Protocol

import httpx


@dataclass(frozen=True)
class ExtractedReceipt:
    raw_text: str
    merchant: str | None
    amount: Decimal
    transaction_date: datetime
    description: str | None
    confidence_score: Decimal


class ReceiptExtractor(Protocol):
    async def extract(
        self,
        *,
        raw_text: str | None,
        image_base64: str | None,
        mime_type: str | None,
    ) -> ExtractedReceipt: ...


_AMOUNT_REGEX = re.compile(
    r"(?:total|grand\s*total|jumlah|bayar|rp\.?)\s*[:=]?\s*(?:rp\.?\s*)?([\d.,]+)",
    re.IGNORECASE,
)
_ISO_DATE_REGEX = re.compile(r"(\d{4}-\d{2}-\d{2})")
_DMY_DATE_REGEX = re.compile(r"(\d{2})/(\d{2})/(\d{4})")


def _parse_indonesian_amount(raw: str) -> Decimal:
    cleaned = raw.strip()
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


class HeuristicReceiptExtractor:
    """Offline deterministic extractor used as fallback & for local dev/tests."""

    async def extract(
        self,
        *,
        raw_text: str | None,
        image_base64: str | None,
        mime_type: str | None,
    ) -> ExtractedReceipt:
        text = (raw_text or "").strip()
        if not text:
            raise ValueError("No readable receipt text or OCR content provided.")

        lines = [line.strip() for line in text.splitlines() if line.strip()]
        merchant = lines[0][:160] if lines else None

        amount = Decimal("0.00")
        matches = _AMOUNT_REGEX.findall(text)
        if matches:
            amount = _parse_indonesian_amount(matches[-1])

        tx_date = datetime.now(UTC)
        iso_match = _ISO_DATE_REGEX.search(text)
        if iso_match:
            tx_date = datetime.fromisoformat(iso_match.group(1)).replace(
                tzinfo=UTC
            )
        else:
            dmy_match = _DMY_DATE_REGEX.search(text)
            if dmy_match:
                day, month, year = (
                    int(dmy_match.group(1)),
                    int(dmy_match.group(2)),
                    int(dmy_match.group(3)),
                )
                tx_date = datetime(year, month, day, tzinfo=UTC)

        confidence = Decimal("0.8500") if amount > 0 else Decimal("0.5000")
        return ExtractedReceipt(
            raw_text=text,
            merchant=merchant,
            amount=amount,
            transaction_date=tx_date,
            description=f"Receipt from {merchant}" if merchant else "Receipt OCR",
            confidence_score=confidence,
        )


class GeminiReceiptExtractor:
    """Gemini API extractor with graceful fallback to HeuristicReceiptExtractor."""

    def __init__(self, api_key: str) -> None:
        self._api_key = api_key.strip()
        self._fallback = HeuristicReceiptExtractor()

    async def extract(
        self,
        *,
        raw_text: str | None,
        image_base64: str | None,
        mime_type: str | None,
    ) -> ExtractedReceipt:
        if not self._api_key:
            return await self._fallback.extract(
                raw_text=raw_text,
                image_base64=image_base64,
                mime_type=mime_type,
            )

        parts: list[dict[str, object]] = [
            {
                "text": (
                    "Extract receipt data as JSON with keys: "
                    "merchant (string|null), amount (number), "
                    "transaction_date (ISO-8601 string), description (string), "
                    "raw_text (string). Return JSON only."
                )
            }
        ]
        if raw_text:
            parts.append({"text": f"Receipt OCR text:\n{raw_text}"})
        if image_base64:
            parts.append(
                {
                    "inline_data": {
                        "mime_type": mime_type or "image/jpeg",
                        "data": image_base64,
                    }
                }
            )

        if self._api_key.startswith("AQ."):
            url = (
                "https://aiplatform.googleapis.com/v1/publishers/google/"
                "models/gemini-2.5-flash:generateContent"
            )
        else:
            url = (
                "https://generativelanguage.googleapis.com/v1beta/models/"
                "gemini-2.5-flash:generateContent"
            )
        try:
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(
                    url,
                    headers={"x-goog-api-key": self._api_key},
                    json={
                        "contents": [{"role": "user", "parts": parts}],
                        "generationConfig": {
                            "responseMimeType": "application/json",
                        },
                    },
                )
                resp.raise_for_status()
                payload = resp.json()

            text_out = payload["candidates"][0]["content"]["parts"][0]["text"]
            parsed = json.loads(text_out)
            amount = Decimal(str(parsed.get("amount", "0"))).quantize(
                Decimal("0.01")
            )
            raw_date = parsed.get("transaction_date")
            tx_date = (
                datetime.fromisoformat(raw_date.replace("Z", "+00:00"))
                if isinstance(raw_date, str)
                else datetime.now(UTC)
            )
            return ExtractedReceipt(
                raw_text=str(parsed.get("raw_text") or raw_text or ""),
                merchant=parsed.get("merchant"),
                amount=amount,
                transaction_date=tx_date,
                description=parsed.get("description"),
                confidence_score=Decimal("0.9200"),
            )
        except Exception:
            if raw_text and raw_text.strip():
                return await self._fallback.extract(
                    raw_text=raw_text,
                    image_base64=image_base64,
                    mime_type=mime_type,
                )
            raise ValueError("External AI extraction service unavailable.")
