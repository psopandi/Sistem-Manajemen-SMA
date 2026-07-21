# Rencana Perbaikan Bertahap (Phased Improvement Plan)

## Fase 1 — Pondasi & Keamanan (Foundation)

**Tujuan:** Memperbaiki celah keamanan kritis dan menyiapkan fondasi untuk workflow engine.

| # | Task | Detail | Prioritas |
|---|------|--------|-----------|
| 1.1 | **Ganti SHA-256 → bcrypt/argon2** | `password_hash` saat ini SHA-256 tanpa salt. Migrasi: tambah kolom `hash_algo`, hash ulang saat login pertama, update worker `index.js:handleLogin` | **Critical** |
| 1.2 | **Token-based auth** | Ganti API Key statis (`MADRASAH_KEY_2024`) dengan JWT/session token per user. `POST /login` return token → disimpan di `flutter_secure_storage` → dikirim sebagai `Authorization: Bearer <token>` | **Critical** |
| 1.3 | **RBAC enforcement di worker** | Middleware di worker: setiap request `POST /query` diverifikasi token-nya, cek role user, blokir akses ke tabel/domain yang bukan wewenangnya | **Tinggi** |
| 1.4 | **Domain-specific endpoints** | Ganti `POST /query` (SQL raw) dengan endpoint per domain: `POST /api/siswa`, `POST /api/nilai`, `POST /api/keuangan`, dll — masing-masing dengan validasi role + domain isolation | **Tinggi** |
| 1.5 | **Tabel `audit_logs`** | `CREATE TABLE audit_logs (id, user_id, role, action, domain, domain_id, old_value TEXT, new_value TEXT, ip_address, created_at)` | **Tinggi** |
| 1.6 | **Auth middleware di worker** | Tambahkan validasi token ke endpoint `/file/*`, `/backup` yang saat ini tanpa auth | **Sedang** |

**File yang diubah:** `worker-api/src/index.js`, `lib/core/network/d1_config.dart`, `lib/core/network/d1_service.dart`, `lib/core/providers/auth_provider.dart`, `schema_lengkap_d1.sql`

**Estimasi:** 3–4 sprint

---

## Fase 2 — Workflow Engine (Inti Alur Kerja)

**Tujuan:** Membangun state machine untuk approval multi-step.

### 2.1 Tabel Workflow

```sql
CREATE TABLE workflow_definitions (
    id TEXT PRIMARY KEY,
    domain TEXT NOT NULL,          -- 'NILAI', 'RAPOR', 'SEMESTER', 'KEUANGAN'
    name TEXT NOT NULL,
    steps TEXT NOT NULL            -- JSON: [{"from":"GM","to":"WK","action":"validate"}, ...]
);

CREATE TABLE workflow_instances (
    id TEXT PRIMARY KEY,
    definition_id TEXT REFERENCES workflow_definitions(id),
    domain_id TEXT NOT NULL,       -- ID record yang di-approve (student_id, class_id, dll)
    current_step INTEGER DEFAULT 0,
    status TEXT DEFAULT 'pending', -- pending, in_progress, approved, rejected
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    completed_at DATETIME
);

CREATE TABLE workflow_actions (
    id TEXT PRIMARY KEY,
    instance_id TEXT REFERENCES workflow_instances(id),
    step INTEGER NOT NULL,
    action TEXT NOT NULL,          -- approve, reject, return
    actor_role TEXT NOT NULL,
    actor_id TEXT NOT NULL,
    notes TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Indeks untuk query cepat
CREATE INDEX idx_workflow_instance_domain ON workflow_instances(domain, domain_id);
CREATE INDEX idx_workflow_actions_instance ON workflow_actions(instance_id);
```

### 2.2 Status Field di Tabel Data

Tambahkan ke setiap tabel yang perlu workflow:

```sql
ALTER TABLE student_grades ADD COLUMN workflow_id TEXT REFERENCES workflow_instances(id);
ALTER TABLE student_grades ADD COLUMN status TEXT DEFAULT 'draft'; -- draft, pending, approved, locked
ALTER TABLE student_grades ADD COLUMN submitted_at DATETIME;
ALTER TABLE student_grades ADD COLUMN submitted_by TEXT;

ALTER TABLE attendance ADD COLUMN workflow_id TEXT;
ALTER TABLE attendance ADD COLUMN status TEXT DEFAULT 'draft';

ALTER TABLE semesters ADD COLUMN workflow_id TEXT; -- (sudah ada is_validated, migrasi bertahap)
```

### 2.3 Worker: Workflow API Endpoints

| Endpoint | Fungsi |
|----------|--------|
| `POST /api/workflow/submit` | Submit data ke workflow (GM submit nilai → pending WK) |
| `POST /api/workflow/approve` | Approve step saat ini (WK approve nilai) |
| `POST /api/workflow/reject` | Reject dengan catatan (kembali ke GM) |
| `GET /api/workflow/pending?role=WK` | List pending approvals untuk role tertentu |
| `GET /api/workflow/history?domain_id=X` | Riwayat approval suatu record |

### 2.4 Flutter: Workflow UI

| Screen | Fungsi |
|--------|--------|
| `wk_pending_approvals_screen.dart` | Daftar pending approval untuk WK (nilai, rapor) |
| `workflow_detail_screen.dart` | Detail + tombol Approve/Reject + notes |
| `gm_submission_status_screen.dart` | GM lihat status submission nilainya (draft/pending/approved/rejected) |

**Estimasi:** 3–4 sprint

---

## Fase 3 — Alur Validasi Akademik (GM → WK → OT)

**Tujuan:** Menerapkan workflow GM input nilai → WK validasi → publish → OT view.

### 3.1 GM: Submit Nilai untuk Validasi

- **Selepas GM input nilai**, ada tombol **"Ajukan Validasi"** (bukan langsung masuk DB final)
- Nilai disimpan sebagai `status: 'draft'`
- Submit → INSERT ke `workflow_instances` + `workflow_actions` → `status: 'pending'`
- Notifikasi ke WK (backend trigger → lihat Fase 4)

### 3.2 WK: Approval Screen

**File:** `wk_pending_approvals_screen.dart`

- List: kelas, mapel, guru, progress input
- Drill-down: lihat nilai per siswa
- Tombol: **Setujui** / **Tolak** (dengan catatan)
- Approve → `status: 'approved'`, data final
- Tolak → `status: 'rejected'`, notifikasi GM, nilai kembali draft

### 3.3 WK: Generate & Validasi Rapor

- Hanya bisa generate rapor jika **semua nilai sudah approved** (cek workflow)
- Generate rapor → insert ke tabel `reports` (tabel baru)
- Validasi rapor → set `reports.status = 'published'`
- Set published → lock nilai (tabel `student_grades` jadi readonly via worker)

### 3.4 OT: View Nilai & Rapor

- OT hanya melihat data dengan `status = 'approved'` atau `'published'`
- Filter di worker: `WHERE status IN ('approved', 'published')`

### 3.5 Tabel Baru: `reports`

```sql
CREATE TABLE reports (
    id TEXT PRIMARY KEY,
    student_id TEXT NOT NULL,
    semester_id TEXT NOT NULL,
    class_id TEXT NOT NULL,
    data JSON NOT NULL,            -- snapshot nilai final saat generate
    status TEXT DEFAULT 'draft',   -- draft, published, archived
    generated_by TEXT,
    validated_by TEXT,
    signed_by_km TEXT,             -- untuk Fase 6
    generated_at DATETIME,
    validated_at DATETIME,
    signed_at DATETIME,
    FOREIGN KEY (student_id) REFERENCES students(id),
    FOREIGN KEY (semester_id) REFERENCES semesters(id),
    FOREIGN KEY (class_id) REFERENCES classes(id)
);
```

**Estimasi:** 3–4 sprint

---

## Fase 4 — Sistem Notifikasi & Event

**Tujuan:** Mengganti pola *pull-based* menjadi *push-based* dengan notifikasi real-time.

### 4.1 Tabel Notifikasi

```sql
CREATE TABLE notifications (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    type TEXT,                     -- approval_required, approved, rejected, payment, announcement
    domain TEXT,
    domain_id TEXT,
    is_read INTEGER DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id)
);
CREATE INDEX idx_notif_user ON notifications(user_id, is_read);
```

### 4.2 Trigger Event di Worker

Setiap kali workflow action terjadi, worker INSERT notifikasi:

| Event | Notifikasi ke | Pesan |
|-------|---------------|-------|
| GM submit nilai | WK | "Guru [nama] mengajukan nilai [mapel] kelas [kelas] untuk validasi" |
| WK approve nilai | GM | "Nilai [mapel] kelas [kelas] telah disetujui" |
| WK reject nilai | GM | "Nilai [mapel] kelas [kelas] ditolak: [alasan]" |
| WK publish rapor | OT | "Rapor ananda [nama] sudah terbit. Silakan lihat di menu Akademik" |
| AK verify pembayaran | OT, Wali Kelas | "Pembayaran SPP ananda [nama] bulan [bulan] telah diterima" |
| WK/SA create announcement | Sesuai target_role | [judul pengumuman] |

### 4.3 Polling / Real-time

- **Opsi A (sederhana):** Polling setiap 30–60 detik dari Flutter via `Timer.periodic`
- **Opsi B (lanjutan):** Gunakan Cloudflare Queues atau WebSocket untuk push

### 4.4 Flutter UI

| Screen | Fungsi |
|--------|--------|
| `notification_bell_widget.dart` | Bell icon + badge count di top bar semua role |
| `notification_list_screen.dart` | Daftar notifikasi, bisa tap untuk navigate ke konteks |
| `notification_badge_provider.dart` | Riverpod provider untuk unread count |

**Estimasi:** 2–3 sprint

---

## Fase 5 — Perbaikan Alur Keuangan (AK → KM → OT)

**Tujuan:** Menambahkan validasi dan notifikasi di domain keuangan.

### 5.1 Pemisahan Domain Keuangan

- Semua query AK **hanya bisa akses** tabel: `pembayaran_spp`, `operational_expenses`, `other_fees`, `other_fee_payments`, `students` (read-only), `classes` (read-only)
- Worker enforce: jika role `AK`, query ke `student_grades`, `attendance`, `teaching_schedules` **diblokir**

### 5.2 Approval Pembayaran Besar

- Pembayaran di atas threshold (misal Rp 5jt) → perlu approval KM
- INSERT ke `workflow_instances` domain `KEUARAN` → WK/KM approve

### 5.3 Integrasi SPP ke Wali Kelas & OT

- Setiap pembayaran SPP diverifikasi AK → notifikasi ke Wali Kelas + OT
- Wali Kelas dapat lihat **status pembayaran siswa di kelasnya** (menu baru: `wali_kelas_keuangan_screen.dart`, view-only)

### 5.4 Tabel: `payment_verifications`

```sql
CREATE TABLE payment_verifications (
    id TEXT PRIMARY KEY,
    payment_id TEXT NOT NULL,
    status TEXT DEFAULT 'pending', -- pending, verified, rejected
    verified_by TEXT,
    verified_at DATETIME,
    notes TEXT,
    FOREIGN KEY (payment_id) REFERENCES pembayaran_spp(id)
);
```

**Estimasi:** 2 sprint

---

## Fase 6 — Integrasi Bimbel (GB) & Tanda Tangan KM

**Tujuan:** Menutup celah oversight GB dan memberikan KM peran approval final.

### 6.1 GB → WK: Validasi Nilai Bimbel

- Sama seperti GM: GB input nilai bimbel → submit ke WK → WK approve
- Tambahkan `workflow_id` dan `status` ke `bimbel_progress`
- WK mendapat notifikasi "Guru Bimbel [nama] mengajukan nilai program [program]"
- WK lihat di screen approval yang sama (filter by domain `BIMBEL`)

### 6.2 Laporan Bimbel ke WK/KM

- WK lihat rekap progres bimbel per program
- KM lihat laporan makro bimbel (view-only, dari data approved)

### 6.3 KM: Counter-sign Rapor

- Setelah WK publish rapor → notifikasi KM "Rapor semester [nama] siap ditandatangani"
- KM buka `km_sign_reports_screen.dart` → lihat daftar rapor → **Tanda Tangan Digital**
- Update `reports.signed_by_km = user_id` + `reports.signed_at = now`
- Rapor baru **terbit ke OT** setelah ditandatangani KM

### 6.4 Tanda Tangan Digital (Sederhana)

- Cukup dengan konfirmasi + catatan timestamp + nama di PDF
- Di preview rapor PDF, tambahkan: "Kepala Madrasah, [nama]" + ttd digital (base64 signature image jika ada)

**Estimasi:** 2–3 sprint

---

## Fase 7 — Audit Trail & Monitoring

**Tujuan:** Membangun sistem logging komprehensif dan dashboard monitoring.

### 7.1 Audit Trail (Lanjutan)

- Setiap operasi write INSERT/UPDATE/DELETE → catat ke `audit_logs`
- Worker secara otomatis mencatat: `user_id`, `role`, `action`, `domain`, `domain_id`, `old_value` (JSON), `new_value` (JSON), `ip`, `timestamp`
- Gunakan **tabel audit terpisah** (bisa di-DB yang sama atau terpisah)

### 7.2 Dashboard Monitoring untuk SA

**File:** `monitoring_screen.dart` upgrade

| Fitur | Detail |
|-------|--------|
| **Workflow Overview** | Jumlah submission pending/approved/rejected per domain |
| **Guru Compliance** | % guru yang sudah submit nilai, % approved |
| **Approval SLA** | Rata-rata waktu approval (dari submit ke approve) |
| **Activity Timeline** | Timeline real-time aktivitas user |
| **Anomaly Detection** | Flag aktivitas mencurigakan (login malam, akses di luar jam, dll) |

### 7.3 Tabel: `activity_logs` (denormalized untuk performa query)

```sql
CREATE TABLE activity_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    role TEXT,
    action TEXT,
    domain TEXT,
    description TEXT,
    ip_address TEXT,
    user_agent TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX idx_activity_logs_role ON activity_logs(role, created_at);
CREATE INDEX idx_activity_logs_domain ON activity_logs(domain, created_at);
```

### 7.4 Ekspor Log

- SA bisa download log dalam format CSV/Excel
- Filter by role, domain, date range, user

**Estimasi:** 2 sprint

---

## Ringkasan Timeline & Dependensi

```
Fase 1 (Foundation) ──────────────────────┐
                                          ▼
Fase 2 (Workflow Engine) ◄──── depends on 1
                                          ▼
                    ┌──────────────────────┼──────────────────────┐
                    ▼                      ▼                      ▼
           Fase 3 (Akademik)      Fase 5 (Keuangan)      Fase 6 (Bimbel+KM)
           depends on 1,2         depends on 1,2         depends on 1,2,3
                    |                      |                      |
                    └──────────────────────┼──────────────────────┘
                                           ▼
                                   Fase 4 (Notifikasi)
                                   depends on 3,5,6
                                           ▼
                                   Fase 7 (Audit & Monitor)
                                   depends on 1,2,4
```

| Fase | Sprint | Prioritas | Risiko |
|------|--------|-----------|--------|
| 1 – Foundation | 3–4 | **Wajib (Security)** | Migrasi hash tanpa lock user |
| 2 – Workflow Engine | 3–4 | **Wajib** | Kompleksitas state machine |
| 3 – Validasi Akademik | 3–4 | **Tinggi** | Perubahan alur GM (kebiasaan baru) |
| 4 – Notifikasi | 2–3 | **Sedang** | Poling vs real-time tradeoff |
| 5 – Keuangan | 2 | **Sedang** | Isolasi domain |
| 6 – Bimbel + KM | 2–3 | **Rendah** | GB workflow baru |
| 7 – Audit & Monitor | 2 | **Rendah** | Performance audit write |

**Total estimasi:** 17–24 sprint (~4–6 bulan dengan 1 sprint/minggu)
