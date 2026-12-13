from uuid import uuid4

from fastapi.testclient import TestClient

from tests.conftest import auth_headers


def _setup_workspace(
    client: TestClient,
    email: str = "email-owner@wf.test",
) -> tuple[dict[str, str], dict[str, object]]:
    headers = auth_headers(auth_user_id=uuid4(), email=email)
    client.post(
        "/api/v1/family",
        headers=headers,
        json={
            "name": "Family Email",
            "currency_code": "IDR",
            "owner_display_name": "Ayah",
        },
    )
    cat = client.post(
        "/api/v1/categories",
        headers=headers,
        json={"name": "Dining", "type": "expense"},
    ).json()["data"]
    return headers, cat


def test_email_account_sync_deduplication_and_draft_approval(
    client: TestClient,
) -> None:
    owner_headers, category = _setup_workspace(client)

    # Connect Gmail account
    acc_resp = client.post(
        "/api/v1/email/accounts",
        headers=owner_headers,
        json={"email_address": "Ayah@Gmail.com", "provider": "gmail"},
    )
    assert acc_resp.status_code == 201
    account = acc_resp.json()["data"]
    assert account["email_address"] == "ayah@gmail.com"
    assert account["provider"] == "gmail"

    # Sync 1 valid BCA transaction email + 1 promo newsletter email
    sync_payload = {
        "email_account_id": account["id"],
        "messages": [
            {
                "provider_message_id": "gmail-msg-bca-001",
                "sender": "bca@bca.co.id",
                "subject": "Notifikasi Transaksi QRIS BCA",
                "body": (
                    "Transaksi QRIS BCA Berhasil\n"
                    "Tanggal: 2026-12-13\n"
                    "Merchant: Kopi Kenangan GI\n"
                    "Nominal: IDR 45.000,00\n"
                ),
                "received_at": "2026-12-13T05:00:00Z",
            },
            {
                "provider_message_id": "gmail-msg-promo-002",
                "sender": "promo@store.example.com",
                "subject": "Flash Sale 90% Off!",
                "body": "Belanja sekarang dan dapatkan diskon menarik.",
                "received_at": "2026-12-13T05:10:00Z",
            },
        ],
    }

    sync_resp = client.post(
        "/api/v1/email/sync",
        headers=owner_headers,
        json=sync_payload,
    )
    assert sync_resp.status_code == 200
    sync_data = sync_resp.json()["data"]
    assert sync_data["parsed_count"] == 1
    assert sync_data["ignored_count"] == 1
    assert sync_data["skipped_duplicates"] == 0
    assert len(sync_data["created_drafts"]) == 1

    draft = sync_data["created_drafts"][0]
    assert draft["source_type"] == "email"
    assert draft["merchant"] == "Kopi Kenangan GI"
    assert draft["amount"] == "45000.00"
    assert draft["status"] == "pending_review"

    # Re-syncing the exact same messages skips both as duplicates!
    resync_resp = client.post(
        "/api/v1/email/sync",
        headers=owner_headers,
        json=sync_payload,
    )
    assert resync_resp.status_code == 200
    resync_data = resync_resp.json()["data"]
    assert resync_data["parsed_count"] == 0
    assert resync_data["ignored_count"] == 0
    assert resync_data["skipped_duplicates"] == 2
    assert resync_data["created_drafts"] == []

    # List & get email messages
    msgs = client.get("/api/v1/email/messages", headers=owner_headers).json()[
        "data"
    ]
    assert len(msgs) == 2
    msg_detail = client.get(
        f"/api/v1/email/messages/{msgs[0]['id']}",
        headers=owner_headers,
    )
    assert msg_detail.status_code == 200

    # Approve the email draft -> becomes Transaction with source='email'
    approve_resp = client.post(
        f"/api/v1/drafts/{draft['id']}/approve",
        headers=owner_headers,
        json={"category_id": category["id"]},
    )
    assert approve_resp.status_code == 200
    assert approve_resp.json()["data"]["transaction"]["source"] == "email"
    assert approve_resp.json()["data"]["transaction"]["amount"] == "45000.00"

    # Audit logs recorded EMAIL_SYNC_STARTED, EMAIL_PARSED, EMAIL_SYNC_COMPLETED
    logs = client.get(
        "/api/v1/admin/audit-logs?limit=50",
        headers=owner_headers,
    ).json()["data"]["items"]
    actions = {item["action"] for item in logs}
    assert {
        "EMAIL_SYNC_STARTED",
        "EMAIL_PARSED",
        "EMAIL_SYNC_COMPLETED",
        "DRAFT_CREATED",
        "DRAFT_APPROVED",
    }.issubset(actions)

    # Disconnect email account
    del_resp = client.delete(
        f"/api/v1/email/accounts/{account['id']}",
        headers=owner_headers,
    )
    assert del_resp.status_code == 200
    assert del_resp.json()["data"]["is_active"] is False


def test_email_rbac_and_family_isolation(client: TestClient) -> None:
    owner_a, _ = _setup_workspace(client, "email-a@wf.test")
    owner_b, _ = _setup_workspace(client, "email-b@wf.test")

    child_headers = auth_headers(auth_user_id=uuid4(), email="email-child@wf.test")
    child_uid = client.get("/api/v1/auth/me", headers=child_headers).json()[
        "data"
    ]["id"]
    client.post(
        "/api/v1/family/members",
        headers=owner_a,
        json={"display_name": "Anak", "role": "child", "user_id": child_uid},
    )

    acc_a = client.post(
        "/api/v1/email/accounts",
        headers=owner_a,
        json={"email_address": "familya@gmail.com"},
    ).json()["data"]

    # Child cannot view or connect email accounts
    assert (
        client.get("/api/v1/email/accounts", headers=child_headers).status_code
        == 403
    )
    assert (
        client.post(
            "/api/v1/email/accounts",
            headers=child_headers,
            json={"email_address": "child@gmail.com"},
        ).status_code
        == 403
    )

    # Owner B cannot sync or delete Family A's email account
    assert (
        client.delete(
            f"/api/v1/email/accounts/{acc_a['id']}",
            headers=owner_b,
        ).status_code
        == 404
    )


def test_wondr_bni_parser_extracts_topup_and_ignores_failed_tx(
    client: TestClient,
) -> None:
    owner_headers, _ = _setup_workspace(client, "wondr-owner@wf.test")
    account = client.post(
        "/api/v1/email/accounts",
        headers=owner_headers,
        json={"email_address": "hadyan@gmail.com", "provider": "gmail"},
    ).json()["data"]

    resp = client.post(
        "/api/v1/email/sync",
        headers=owner_headers,
        json={
            "email_account_id": account["id"],
            "messages": [
                {
                    "provider_message_id": "wondr-msg-001",
                    "sender": "wondr@bni.co.id",
                    "subject": "Top-up berhasil!",
                    "body": (
                        "Hai HADYAN FACHRI,\n"
                        "Kamu baru aja top-up TapCash.\n"
                        "Tanggal\t12 Des 2026\n"
                        "Waktu\t06:24:53 WIB\n"
                        "Nominal\tRp40.000\n"
                        "Biaya admin\tGratis\n"
                        "Total\tRp40.000\n"
                        "Ref ID\t2026121206244667708\n"
                    ),
                    "received_at": "2026-12-12T06:25:00Z",
                },
                {
                    "provider_message_id": "wondr-msg-002",
                    "sender": "wondr@bni.co.id",
                    "subject": "Transaksi belum berhasil",
                    "body": (
                        "Transaksi belum berhasil. Hai, HADYAN FACHRI. "
                        "Pembayaran Rp10.000 gagal diproses."
                    ),
                    "received_at": "2026-12-13T06:04:00Z",
                },
            ],
        },
    )
    assert resp.status_code == 200
    data = resp.json()["data"]
    assert data["parsed_count"] == 1
    assert data["ignored_count"] == 1
    assert len(data["created_drafts"]) == 1

    draft = data["created_drafts"][0]
    assert draft["merchant"] == "Top-up TapCash"
    assert draft["amount"] == "40000.00"
    assert draft["transaction_date"].startswith("2026-12-12")
    assert "2026121206244667708" in draft["description"]

