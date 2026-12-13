from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def _setup_workspace(
    client: TestClient,
    email: str = "ocr-owner@wf.test",
) -> tuple[dict[str, str], dict[str, object]]:
    headers = auth_headers(auth_user_id=uuid4(), email=email)
    client.post(
        "/api/v1/family",
        headers=headers,
        json={
            "name": "Family OCR",
            "currency_code": "IDR",
            "owner_display_name": "Ayah",
        },
    )
    cat = client.post(
        "/api/v1/categories",
        headers=headers,
        json={"name": "Groceries", "type": "expense"},
    ).json()["data"]
    return headers, cat


def test_receipt_extract_review_and_approve_to_transaction(
    client: TestClient,
) -> None:
    owner_headers, category = _setup_workspace(client)

    extract_resp = client.post(
        "/api/v1/receipts/extract",
        headers=owner_headers,
        json={
            "image_url": "https://storage.example.com/receipts/struk-01.jpg",
            "raw_text": (
                "INDOMARET SUDIRMAN\n"
                "Tanggal: 2026-12-12\n"
                "Roti Tawar 15.000\n"
                "Susu UHT 22.500\n"
                "TOTAL Rp 37.500\n"
            ),
        },
    )
    assert extract_resp.status_code == 201
    payload = extract_resp.json()["data"]
    job = payload["job"]
    draft = payload["draft"]

    assert job["status"] == "completed"
    assert draft["source_type"] == "ocr"
    assert draft["status"] == "pending_review"
    assert draft["merchant"] == "INDOMARET SUDIRMAN"
    assert draft["amount"] == "37500.00"

    # Fetch OCR job status
    job_resp = client.get(
        f"/api/v1/receipts/jobs/{job['id']}",
        headers=owner_headers,
    )
    assert job_resp.status_code == 200
    assert job_resp.json()["data"]["status"] == "completed"

    # Edit draft before approval
    patch_resp = client.patch(
        f"/api/v1/drafts/{draft['id']}",
        headers=owner_headers,
        json={
            "merchant": "Indomaret Sudirman",
            "amount": "38000.00",
            "suggested_category_id": category["id"],
        },
    )
    assert patch_resp.status_code == 200
    assert patch_resp.json()["data"]["amount"] == "38000.00"

    # Approve draft -> converts into a real transaction with source='ocr'
    approve_resp = client.post(
        f"/api/v1/drafts/{draft['id']}/approve",
        headers=owner_headers,
        json={},
    )
    assert approve_resp.status_code == 200
    approved = approve_resp.json()["data"]
    assert approved["draft"]["status"] == "approved"
    assert approved["transaction"]["source"] == "ocr"
    assert approved["transaction"]["amount"] == "38000.00"
    assert approved["transaction"]["merchant"] == "Indomaret Sudirman"

    # Re-approving an already approved draft fails with 400
    second_approve = client.post(
        f"/api/v1/drafts/{draft['id']}/approve",
        headers=owner_headers,
        json={},
    )
    assert second_approve.status_code == 400

    # Audit logs recorded OCR_STARTED, OCR_COMPLETED, DRAFT_CREATED, DRAFT_APPROVED
    logs = client.get(
        "/api/v1/admin/audit-logs?limit=50",
        headers=owner_headers,
    ).json()["data"]["items"]
    actions = {item["action"] for item in logs}
    assert {
        "OCR_STARTED",
        "OCR_COMPLETED",
        "DRAFT_CREATED",
        "DRAFT_APPROVED",
        "TRANSACTION_CREATED",
    }.issubset(actions)


def test_receipt_extraction_failure_and_draft_rejection(
    client: TestClient,
) -> None:
    owner_headers, _category = _setup_workspace(client, "ocr-fail@wf.test")

    # Missing raw_text & no GEMINI_API_KEY -> OCR_FAILED (422) + audit log
    failed_resp = client.post(
        "/api/v1/receipts/extract",
        headers=owner_headers,
        json={
            "image_url": "https://storage.example.com/receipts/blank.jpg",
            "raw_text": "",
        },
    )
    assert failed_resp.status_code == 422
    assert failed_resp.json()["error"]["code"] == "OCR_FAILED"

    # Create a valid draft then reject it
    ok_resp = client.post(
        "/api/v1/receipts/extract",
        headers=owner_headers,
        json={
            "image_url": "https://storage.example.com/receipts/struk-02.jpg",
            "raw_text": "Kopi Kenangan\nTotal: Rp 28.000",
        },
    )
    assert ok_resp.status_code == 201
    draft_id = ok_resp.json()["data"]["draft"]["id"]

    reject_resp = client.post(
        f"/api/v1/drafts/{draft_id}/reject",
        headers=owner_headers,
    )
    assert reject_resp.status_code == 200
    assert reject_resp.json()["data"]["status"] == "rejected"

    # Verify OCR_FAILED and DRAFT_REJECTED in audit logs
    logs = client.get(
        "/api/v1/admin/audit-logs?limit=50",
        headers=owner_headers,
    ).json()["data"]["items"]
    actions = {item["action"] for item in logs}
    assert {"OCR_FAILED", "DRAFT_REJECTED"}.issubset(actions)


def test_drafts_rbac_and_family_isolation(client: TestClient) -> None:
    owner_a, _cat_a = _setup_workspace(client, "draft-a@wf.test")
    owner_b, _cat_b = _setup_workspace(client, "draft-b@wf.test")

    child_headers = auth_headers(auth_user_id=uuid4(), email="draft-child@wf.test")
    child_uid = client.get("/api/v1/auth/me", headers=child_headers).json()[
        "data"
    ]["id"]
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Anak", "role": "child", "user_id": child_uid},
    )

    # Child can upload/extract a receipt
    child_extract = client.post(
        "/api/v1/receipts/extract",
        headers=child_headers,
        json={
            "image_url": "https://storage.example.com/receipts/child.jpg",
            "raw_text": "Kantin Sekolah\nTotal Rp 15.000",
        },
    )
    assert child_extract.status_code == 201
    draft_id = child_extract.json()["data"]["draft"]["id"]

    # Child cannot approve or reject drafts (Owner/Parent only)
    assert (
        client.post(
            f"/api/v1/drafts/{draft_id}/reject",
            headers=child_headers,
        ).status_code
        == 403
    )

    # Owner B cannot view Family A's draft -> 404 DRAFT_NOT_FOUND
    cross_get = client.get(f"/api/v1/drafts/{draft_id}", headers=owner_b)
    assert cross_get.status_code == 404
    assert cross_get.json()["error"]["code"] == "DRAFT_NOT_FOUND"
