# WorthFlow — Family Financial OS

WorthFlow adalah platform manajemen keuangan keluarga (**mobile-first**, **offline-first**) untuk mengumpulkan, mengorganisasi, memverifikasi, dan menganalisis aktivitas keuangan keluarga dalam satu sistem terpadu.

---

## Core MVP Features

- **Authentication & Family Workspace**: Verifikasi JWT Supabase, auto-provisioning user, manajemen anggota keluarga (termasuk anggota tanpa akun login), serta RBAC (`owner`, `parent`, `child`, `viewer`) dengan isolasi data per keluarga.
- **Offline-First Transactions & Sync Engine**: Penyimpanan lokal **Drift (SQLite)**, *pending sync queue* FIFO (`CREATE`/`UPDATE`/`DELETE`), retry otomatis, *Last-Write-Wins*, dan indikator status sinkronisasi (*Synced / Pending / Syncing / Failed*).
- **Dashboard V2 & Asset Tracking**: Net Cash Flow, Total Income vs Expense, pelacakan aset & kewajiban (`cash`, `bank`, `ewallet`, `gold`, `crypto`, `stock`, `property`, `loan`), riwayat valuasi, dan perhitungan **Family Net Worth**.
- **Receipt OCR & AI Extraction**: Ekstraksi struk berbasis Gemini API (dengan fallback heuristik offline) → `TransactionDraft` → alur **Human Verification** (*Review / Edit / Approve / Reject*).
- **Email Bank Ingestion**: Koneksi akun Gmail, parser notifikasi transaksi BCA (MVP 1 bank), deteksi duplikasi berbasis `UNIQUE provider_message_id`, dan pembuatan draft kandidat transaksi.
- **Export, Google Sheets & Admin Console**: Export CSV (`transactions.csv`, `assets.csv`), Excel multi-sheet (`.xlsx`), Google Sheets snapshot sync, **Immutable Audit Logs** (`JSONB`), dan Admin Monitoring Console khusus `owner`.
- **Security & CI/CD**: Security headers middleware, CORS terkonfigurasi, sliding-window rate limiting (`120/min` default, `10/min` OCR, `5/min` Email Sync), serta GitHub Actions CI (`pytest`, Alembic check, `flutter analyze`, `flutter test`).

---

## Technology Stack

- **Mobile & Web Admin**: Flutter, Riverpod, GoRouter, Dio, Drift (SQLite), Flutter Secure Storage
- **Backend API**: FastAPI, SQLAlchemy 2.0 Async (`psycopg` v3), Alembic, Pydantic v2, PyJWT, OpenPyXL
- **Database & Auth**: Supabase PostgreSQL & Supabase Auth
- **DevOps**: Docker Compose & GitHub Actions CI

---

## Repository Structure

```text
WorthFlow/
├── .github/workflows/ci.yml   # GitHub Actions CI (Backend + Flutter)
├── backend/                   # FastAPI backend, Alembic migrations, pytest suite
├── docs/                      # 46 engineering docs (PRD, Architecture, Security, ADRs)
├── worthflow/                 # Flutter app (Android + Web) & widget/unit tests
├── docker-compose.yml
└── README.md
```

---

## Getting Started

### 1. Backend Setup & Database Migration

```powershell
Copy-Item backend\.env.example backend\.env
# Isi DATABASE_URL, SUPABASE_*, JWT_SECRET, dan opsional GEMINI_API_KEY di backend\.env

cd backend
.\.venv\Scripts\alembic.exe upgrade head
```

Jalankan dengan Docker Compose dari root repository:

```powershell
docker compose up --build
```

- API Base URL: `http://localhost:8000/api/v1`
- Health Check: `GET http://localhost:8000/api/v1/admin/health`
- OpenAPI Docs: `http://localhost:8000/docs`

### 2. Run Backend Tests

```powershell
cd backend
.\.venv\Scripts\pytest.exe -v
```

### 3. Run Flutter App & Tests

```powershell
cd worthflow
flutter pub get
flutter analyze
flutter test
flutter run
```

---

## Documentation

Seluruh 46 dokumen spesifikasi produk, arsitektur, ERD, API contract, keamanan, DevOps, dan 10 ADR tersedia di folder [`docs`](docs).

## Project Status

**MVP Complete — Ready for Phase 09 (Family Beta 30 Days)**
