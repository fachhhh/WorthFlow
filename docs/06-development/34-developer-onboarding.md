# Developer Onboarding

Version: 1.1

---

# 1. Purpose

Dokumen ini menjelaskan langkah-langkah yang diperlukan agar developer baru dapat menjalankan proyek WorthFlow secara lokal.

Tujuan utama:

- Mempercepat proses onboarding.
- Menstandarkan environment pengembangan.
- Mengurangi konfigurasi manual.
- Memastikan seluruh developer menggunakan setup yang konsisten.

Target waktu onboarding:

**≤ 30 menit**

---

# 2. Project Overview

WorthFlow terdiri dari beberapa komponen.

```
Flutter Mobile
        │
Flutter Web
        │
 REST API
        │
    FastAPI
        │
 PostgreSQL (Supabase)
        │
───────────────
OCR Worker
Email Parser
Analytics
```

---

# 3. Prerequisites

Pastikan software berikut telah terpasang.

| Software | Minimum Version |
|-----------|-----------------|
| Git | Latest |
| Flutter | Stable |
| Dart | Stable |
| Python | 3.12+ |
| Docker Desktop | Latest |
| VS Code / Android Studio | Latest |
| PostgreSQL Client (opsional) | Latest |

---

# 4. Recommended IDE Extensions

## VS Code

Install extension berikut.

Flutter

Dart

Python

Docker

GitLens

Error Lens

YAML

REST Client

Markdown All in One

SQLite Viewer

---

# 5. Clone Repository

```bash
git clone https://github.com/<username>/worthflow.git

cd worthflow
```

---

# 6. Repository Structure

```text
WorthFlow/
├── backend/
├── docs/
├── worthflow/
├── docker-compose.yml
└── README.md
```

Keterangan:

- `backend/` berisi FastAPI backend.
- `worthflow/` berisi Flutter application.
- `docs/` berisi project documentation dan ADR.
- `docker-compose.yml` digunakan untuk local development.

Backend tidak berada di `services/backend/` pada struktur repository aktif.

---

# 7. Environment Variables

Masuk ke folder backend.

```bash
cd backend
```

Salin file contoh konfigurasi.

Windows PowerShell:

```powershell
Copy-Item .env.example .env
```

Linux / macOS:

```bash
cp .env.example .env
```

Isi hanya environment variables yang telah didefinisikan pada `backend/.env.example`.

Jangan menambahkan credential yang belum dibutuhkan current phase.

Jangan pernah melakukan commit file `backend/.env`.

---

# 8. Backend Setup

Masuk ke folder backend.

```bash
cd backend
```

Buat virtual environment.

```bash
python -m venv .venv
```

Aktifkan environment.

Linux / macOS

```bash
source .venv/bin/activate
```

Windows

```powershell
.venv\Scripts\activate
```

Install dependency.

```bash
pip install -r requirements.txt
```

Jalankan server.

```bash
uvicorn app.main:app --reload
```

Backend tersedia di.

```
http://localhost:8000
```

---

# 9. Mobile Setup

Masuk ke folder Flutter application.

```bash
cd worthflow
```

Install dependency.

```bash
flutter pub get
```

Jalankan aplikasi.

```bash
flutter run
```

---

# 10. Web Setup

Flutter Web menggunakan project Flutter yang sama dengan Mobile Application.

Dari repository root, masuk ke folder Flutter application.

```bash
cd worthflow
```

Install dependency.

```bash
flutter pub get
```

Jalankan aplikasi melalui Chrome.

```bash
flutter run -d chrome
```

---

# 11. Database Setup

WorthFlow menggunakan Supabase PostgreSQL sebagai database utama.

Pada Phase 02, database setup hanya mencakup konfigurasi environment dan verifikasi koneksi dari backend ke Supabase.

Langkah setup:

1. Buat atau gunakan project Supabase development.
2. Salin database connection URL dan environment variable yang dibutuhkan.
3. Isi file `backend/.env` berdasarkan `backend/.env.example`.
4. Jalankan backend dan verifikasi koneksi database.

Contoh variable utama:

```env
DATABASE_URL=
SUPABASE_URL=
SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE_KEY=
```

Database schema dan migration belum dijalankan pada Phase 02.

Migration akan ditambahkan pada phase database foundation menggunakan Alembic dan disimpan dalam struktur repository yang ditentukan pada phase tersebut.

---

# 12. OCR Worker

OCR Worker merupakan komponen future phase dan belum tersedia pada repository aktif.

Komponen ini nantinya akan menangani pemrosesan OCR untuk receipt image sebelum hasilnya diteruskan ke backend untuk proses verifikasi pengguna.

Pada Phase 02, developer tidak perlu:

* Menjalankan OCR Worker.
* Menginstal dependency OCR.
* Membuat folder `services/ocr-worker`.
* Menambahkan konfigurasi worker.

Implementasi dan setup OCR Worker akan dilakukan pada phase yang secara khusus membahas OCR pipeline.

---

# 13. Email Parser

Email Parser merupakan komponen future phase dan belum tersedia pada repository aktif.

Komponen ini nantinya akan menangani parsing email transaksi sebelum data kandidat diteruskan ke backend untuk proses verifikasi pengguna.

Pada Phase 02, developer tidak perlu:

* Menjalankan Email Parser.
* Menginstal dependency email parser.
* Membuat folder `services/email-parser`.
* Menambahkan konfigurasi parser.

Implementasi dan setup Email Parser akan dilakukan pada phase yang secara khusus membahas email ingestion pipeline.

---

# 14. Running Tests

Backend.

```bash
pytest
```

Flutter.

```bash
flutter test
```

Integration Test.

```bash
flutter test integration_test
```

---

# 15. Static Analysis

Python.

```bash
ruff check

black --check

mypy .
```

Flutter.

```bash
dart analyze

dart format .
```

Semua lint harus lolos sebelum commit.

---

# 16. Docker (Optional)

Menjalankan seluruh service.

```bash
docker compose up
```

Menghentikan service.

```bash
docker compose down
```

---

# 17. CI/CD Pipeline

Setiap Push atau Pull Request akan menjalankan.

- Build
- Lint
- Unit Test
- API Test
- Security Scan

Status pipeline dapat dilihat pada GitHub Actions.

---

# 18. Branch Workflow

Gunakan branch.

```
feature/

bugfix/

hotfix/

docs/

refactor/
```

Contoh.

```
feature/offline-sync

feature/dashboard

bugfix/login
```

---

# 19. Commit Workflow

Gunakan Conventional Commits.

Contoh.

```
feat(transaction): add recurring transaction

fix(auth): refresh expired token

docs(api): update endpoint

test(sync): improve queue testing
```

---

# 20. Development Workflow

```
Pull Latest

↓

Create Branch

↓

Development

↓

Testing

↓

Commit

↓

Push

↓

Pull Request

↓

Review

↓

Merge
```

---

# 21. Common Commands

Backend.

```bash
uvicorn app.main:app --reload
```

Run Tests.

```bash
pytest
```

Flutter.

```bash
flutter run
```

Analyze.

```bash
dart analyze
```

Format.

```bash
dart format .
```

---

# 22. Troubleshooting

## Flutter tidak mendeteksi device

Jalankan.

```bash
flutter doctor
```

---

## Dependency gagal

Jalankan.

```bash
flutter clean

flutter pub get
```

---

## Virtual Environment rusak

Hapus.

```
.venv
```

Buat ulang.

```bash
python -m venv .venv
```

---

## Koneksi database gagal

Periksa:

* Nilai `DATABASE_URL` pada `backend/.env`.
* Koneksi internet.
* Status project Supabase development.
* Format PostgreSQL connection URL.
* Konfigurasi SSL database.

Database migration belum digunakan pada Phase 02. Troubleshooting migration akan ditambahkan ketika database foundation dan Alembic sudah diimplementasikan.

---

# 23. Onboarding Checklist

Developer dianggap siap apabila.

* [ ] Backend berjalan
* [ ] Flutter Mobile atau Flutter Web dapat dijalankan
* [ ] Backend terhubung ke Supabase development
* [ ] Health Check dapat diakses
* [ ] Dependency project berhasil di-install
* [ ] Tidak ada error pada startup

---

# 24. References

Dokumen terkait.

- 20-cicd.md
- 21-deployment-guide.md
- 30-coding-standards.md
- 31-design-system.md
- 33-contributing.md

---

# 25. Future Improvements

Roadmap.

- One-command setup script
- Dev Container (VS Code)
- Docker Development Environment
- Local Supabase Emulator
- Automated Environment Validation
- Interactive Onboarding Guide

---

# 26. Summary

Dokumen ini menyediakan panduan lengkap bagi developer baru untuk menjalankan WorthFlow mulai dari persiapan environment, konfigurasi backend, frontend, database, worker, hingga proses testing dan workflow pengembangan.

Dengan mengikuti langkah-langkah ini, developer diharapkan dapat mulai berkontribusi dalam waktu kurang dari 30 menit dengan lingkungan kerja yang konsisten dan terdokumentasi.