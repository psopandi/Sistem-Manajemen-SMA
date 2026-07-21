# Rencana Perbaikan Modul Operator Data (OP)

## Ringkasan

Modul OP mencakup **11 halaman** (Dashboard, Tahun Ajaran, Jurusan, Guru, Siswa, Kelas, Mapel, Ekskul, Bimbel, Peserta Bimbel, Peserta Ekskul) + 1 service layer (`MasterService`) + 1 provider. OP adalah **Single Source of Truth** untuk semua data master.

**Temuan kritis:** Auto-create akun (saat tambah siswa/guru) **rusak total** — INSERT ke kolom yang tidak ada di tabel `users`. Ini adalah **prioritas #1**.

Dokumen ini merinci **~40 item perbaikan** dalam 6 fase.

---

## Fase 0 — Perbaikan Darurat (P0, 2 hari)

### 0.1 Auto-Create Akun — Fix Critical

#### Masalah
`master_service.dart:addStudent()` dan `addTeacher()` melakukan INSERT ke tabel `users` dengan kolom yang **tidak sesuai schema**:

| Kode (Salah) | Schema `users` (Benar) |
|--------------|----------------------|
| `password` | `password_hash` |
| `role` | **tidak ada** — harus INSERT ke `user_roles` |
| `ref_id` | **tidak ada** |

#### Perbaikan `addTeacher()` (`master_service.dart:131-148`)

```dart
// SEBELUM (RUSAK):
const sqlUser = """
  INSERT INTO users (id, username, password, role, ref_id, is_active)
  VALUES (?, ?, ?, 'teacher', ?, 1)
""";
await _d1Service.query(sqlUser, params: [
  'usr_${DateTime.now().millisecondsSinceEpoch}',
  username,
  'madrasah123',
  id
]);

// SESUDAH (BENAR):
final userId = 'usr_${DateTime.now().millisecondsSinceEpoch}';
final email = '$username@madrasah.sch.id';

// 1. INSERT ke users
const sqlUser = """
  INSERT INTO users (id, username, full_name, nis_nip, email, password_hash, is_active)
  VALUES (?, ?, ?, ?, ?, ?, 1)
""";
final passwordHash = _sha256('madrasah123');
await _d1Service.query(sqlUser, params: [
  userId, username, teacher.name, teacher.nip, email, passwordHash
]);

// 2. INSERT ke user_roles (role GM = 'r6')
const sqlRole = "INSERT INTO user_roles (user_id, role_id, is_primary) VALUES (?, 'r6', 1)";
await _d1Service.query(sqlRole, params: [userId]);
```

#### Perbaikan `addStudent()` (`master_service.dart:107-124`)

```dart
// SESUDAH (BENAR):
final parentUserId = 'usr_${DateTime.now().millisecondsSinceEpoch + 1}';
final parentEmail = '${student.nis}_parent@madrasah.sch.id';
final parentPasswordHash = _sha256('madrasah123');

// 1. INSERT akun orang tua ke users
const sqlUser = """
  INSERT INTO users (id, username, full_name, email, password_hash, is_active)
  VALUES (?, ?, ?, ?, ?, 1)
""";
await _d1Service.query(sqlUser, params: [
  parentUserId, student.nis, student.parentName ?? 'Wali ${student.name}',
  parentEmail, parentPasswordHash
]);

// 2. INSERT role OT
const sqlRole = "INSERT INTO user_roles (user_id, role_id, is_primary) VALUES (?, 'r8', 1)";
await _d1Service.query(sqlRole, params: [parentUserId]);
```

#### Tambah method `_sha256` di `MasterService`

```dart
import 'package:crypto/crypto.dart';
import 'dart:convert';

String _sha256(String input) {
  return sha256.convert(utf8.encode(input)).toString();
}
```

### 0.2 Konsistensi Nama Tabel

| Kode (Salah) | Schema (Benar) | File:Baris |
|--------------|----------------|------------|
| `audit_log` | **tidak ada** (buat atau hapus query) | `operator_dashboard_screen.dart:100` |

**Opsi:** Buat tabel `audit_logs` di schema, atau hapus query tersebut dan ganti dengan data dari `workflow_actions` / `activity_logs`.

### 0.3 Fix Pembina Ekskul — Pakai ID Bukan Nama

**File:** `operator_master_ekskul.dart:57`

```dart
// SEBELUM (SALAH):
value: t.name,  // menyimpan nama sebagai ID pembina

// SESUDAH (BENAR):
value: t.id,    // menyimpan ID guru
```

Juga update `Extracurricular` model agar `coach` menyimpan ID, bukan nama. Tampilkan nama guru di UI dengan JOIN query atau lookup.

---

## Fase 1 — Tabel & Model (P1, 2 hari)

### 1.1 Tabel `audit_logs`

```sql
CREATE TABLE IF NOT EXISTS audit_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    action TEXT NOT NULL,           -- INSERT, UPDATE, DELETE
    table_name TEXT NOT NULL,
    record_id TEXT,
    description TEXT,
    old_values TEXT,                -- JSON
    new_values TEXT,                -- JSON
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id)
);
CREATE INDEX idx_audit_logs_table ON audit_logs(table_name, created_at);
```

### 1.2 Integrasi Audit Log di `MasterService`

Setiap CRUD operation mencatat ke `audit_logs`:

```dart
Future<void> _logAudit({
  required String userId, required String action,
  required String table, String? recordId,
  String? description, Map<String, dynamic>? oldValues,
  Map<String, dynamic>? newValues,
}) async {
  final id = 'aud_${DateTime.now().millisecondsSinceEpoch}';
  const sql = """
    INSERT INTO audit_logs (id, user_id, action, table_name, record_id, description, old_values, new_values)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  """;
  await _d1Service.query(sql, params: [
    id, userId, action, table, recordId, description,
    oldValues != null ? jsonEncode(oldValues) : null,
    newValues != null ? jsonEncode(newValues) : null,
  ]);
}
```

### 1.3 Model Updates

| Model | Perubahan |
|-------|-----------|
| `AcademicYear` | Tambah field `semester` (Ganjil/Genap) — atau buat model `Semester` terpisah di OP |
| `Extracurricular` | `coach` → simpan `teacherId` (String), bukan nama |
| `Teacher` | Tambah field `email` untuk auto-create akun |

---

## Fase 2 — Perbaikan Per Halaman (P1-P2, 5 sprint)

### 2.1 Dashboard (`operator_dashboard_screen.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| D1 | 100 | Query `audit_log` — tabel tidak ada | **Fase 0.2** — buat tabel atau replace query | 0.5 hari |
| D2 | 63, 87 | Warna `#2B3674` | Ganti ke `Color(0xFF2E7D32)` tema hijau | 0.25 hari |
| D3 | - | Tidak ada auto-refresh | Tambah `Timer.periodic` 60 detik | 0.5 hari |
| D4 | - | Stat cards tidak bisa diklik | Tap card → navigasi ke halaman terkait | 1 hari |
| D5 | - | Tidak ada grafik tren | Tambah chart: tren jumlah siswa per tahun | 2 hari |

### 2.2 Tahun Ajaran (`operator_master_tahun_ajaran.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| T1 | 34 | Hanya field tahun, tanpa semester | Tambah tab/section untuk kelola **semester** (Ganjil/Genap) per tahun ajaran | 2 hari |
| T2 | 72-75 | Warna `Colors.brown` | Ganti ke hijau `#2E7D32` | 0.25 hari |
| T3 | - | Tidak bisa duplikasi tahun ajaran | Tambah tombol "Duplikasi dari Tahun Sebelumnya" — copy struktur semester + jadwal | 2 hari |
| T4 | - | Tidak ada validasi format tahun | Validasi: format `YYYY/YYYY` (contoh: 2026/2027) | 0.5 hari |

### 2.3 Jurusan (`operator_master_jurusan.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| J1 | 143-153 | Warna `Colors.brown` | Ganti ke hijau `#2E7D32` | 0.25 hari |
| J2 | - | Tidak ada import/export Excel | Tambah: download template + import massal | 1.5 hari |
| J3 | - | Tidak bisa set jurusan aktif/non-aktif | Tambah toggle status (soft delete) | 0.5 hari |

### 2.4 Guru (`operator_master_guru.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| G1 | 80-84 | Auto-create akun rusak | **Fase 0.1** | 1 hari |
| G2 | 85 | Password default hardcoded | Ganti jadi generate random: `Random().nextInt(999999).toString().padLeft(6, '0')` | 0.5 hari |
| G3 | - | Tidak ada field email | Tambah field email di form, fallback: `$username@madrasah.sch.id` | 0.5 hari |
| G4 | - | Tidak ada field mapel yang diampu | Tambah multi-select mapel di form guru (INSERT ke `teaching_schedules` atau tabel baru `teacher_subjects`) | 2 hari |
| G5 | - | Tidak ada search/filter | Tambah search by NIP/nama + filter status aktif | 1 hari |
| G6 | 102 | Warna `Colors.brown` | Ganti ke hijau | 0.25 hari |
| G7 | - | Tidak ada fitur reset password | Tambah tombol "Reset Password" → generate random → tampilkan ke OP | 1 hari |

### 2.5 Siswa (`operator_master_siswa.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| S1 | 107-124 | Auto-create akun orang tua rusak | **Fase 0.1** | 1 hari |
| S2 | 85 | Password default hardcoded | Generate random password (6 digit) | 0.5 hari |
| S3 | - | Tidak ada filter by status (aktif/alumni/mutasi) | Tambah dropdown filter status + tampilkan hanya active by default | 1 hari |
| S4 | - | Tidak ada edit orang tua terpisah | Tambah form edit akun orang tua (ganti username, reset password) | 1.5 hari |
| S5 | - | Tidak ada fitur mutasi siswa | Tambah: pilih siswa → pilih kelas tujuan → INSERT log mutasi | 1.5 hari |
| S6 | - | Tidak ada field tambahan (tempat lahir, tgl lahir, alamat, agama) | Tambah kolom di schema + form. Field minimal: `birth_place`, `birth_date`, `address`, `religion`, `gender` | 2 hari |

**Schema update untuk siswa:**

```sql
ALTER TABLE students ADD COLUMN birth_place TEXT;
ALTER TABLE students ADD COLUMN birth_date TEXT;
ALTER TABLE students ADD COLUMN address TEXT;
ALTER TABLE students ADD COLUMN religion TEXT;
ALTER TABLE students ADD COLUMN gender TEXT CHECK (gender IN ('L', 'P'));
```

### 2.6 Kelas (`operator_master_kelas.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| K1 | 51-52 | Warna `#2B3674` | Ganti ke hijau | 0.25 hari |
| K2 | - | Tidak ada level kelas (X/XI/XII) | Tambah kolom `level` di `classes`. Dropdown: X, XI, XII | 1 hari |
| K3 | - | Tidak ada jurusan per kelas | Tambah dropdown jurusan (relasi ke `departments`) | 1 hari |
| K4 | - | Tidak ada import Excel | Tambah import massal kelas dari Excel | 1.5 hari |
| K5 | - | Tidak bisa reorder / urutkan kelas | Tambah drag-and-drop reorder atau field `urutan` | 1 hari |

### 2.7 Mapel (`operator_master_mapel.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| M1 | 41-42 | Warna `#2B3674` | Ganti ke hijau | 0.25 hari |
| M2 | - | Tidak ada kelompok mapel | Tambah dropdown: Nasional, Daerah, Peminatan, Muatan Lokal | 1 hari |
| M3 | - | Tidak bisa duplikasi KKM dari tahun lalu | Tambah tombol "Salin KKM dari Tahun Ajaran Sebelumnya" | 1 hari |
| M4 | - | Tidak ada search/filter | Tambah search by nama/kode | 0.5 hari |

### 2.8 Ekskul (`operator_master_ekskul.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| E1 | 57 | Pembina disimpan sebagai nama (bukan ID) | **Fase 0.3** | 0.5 hari |
| E2 | 86-87 | Warna `Colors.brown` | Ganti ke hijau | 0.25 hari |
| E3 | - | Tidak ada import Excel peserta | Tambah import peserta dari Excel | 1.5 hari |
| E4 | - | Tidak ada jadwal ekskul | Tambah: hari + jam pelaksanaan per ekskul | 2 hari |
| E5 | - | Tidak bisa lihat peserta langsung di halaman ekskul | Gabung halaman `operator_peserta_ekskul.dart` ke tab dalam halaman ekskul | 1 hari |

### 2.9 Bimbel (`operator_master_bimbel.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| B1 | 86-87 | Warna `Colors.brown` | Ganti ke hijau | 0.25 hari |
| B2 | 98 | DELETE langsung (bukan soft delete) | Ganti: `UPDATE bimbel_programs SET is_active = 0 WHERE id = ?` | 0.5 hari |
| B3 | - | Tidak ada jadwal bimbel | Tambah field: hari, jam, ruang per program | 1.5 hari |
| B4 | - | Tidak ada deskripsi program | Tambah field `description` di `bimbel_programs` | 0.5 hari |
| B5 | - | Tidak import/export Excel | Tambah import/export peserta | 1.5 hari |

### 2.10 Peserta Bimbel (`operator_peserta_bimbel.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| P1 | 32 | Warna `#2B3674` | Ganti ke hijau | 0.25 hari |
| P2 | 34-43 | DELETE langsung | Ganti: `UPDATE bimbel_participants SET status = 'inactive' WHERE id = ?` | 0.5 hari |
| P3 | - | Tidak bisa filter siswa by kelas | Tambah dropdown filter kelas di dialog pemilihan siswa | 1 hari |
| P4 | - | Tidak ada export daftar peserta | Export Excel per program bimbel | 1 hari |

### 2.11 Peserta Ekskul (`operator_peserta_ekskul.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| X1 | 59 | Warna `#2B3674` | Ganti ke hijau | 0.25 hari |
| X2 | ❌ | **Tidak ada di sidebar menu** | Tambah ke `_menuItems` di dashboard atau gabung ke halaman ekskul sebagai tab | 0.5 hari |
| X3 | 34-43 | DELETE langsung | Ganti soft delete (tambah kolom `is_active` di `ekskul_participants`) | 0.5 hari |
| X4 | - | Tidak ada search siswa | Tambah search di dialog pemilihan | 0.5 hari |

---

## Fase 3 — Service Layer (P2, 2 sprint)

### 3.1 `MasterService` — Perbaikan Umum

| Masalah | Perbaikan |
|---------|-----------|
| `addStudent()` INSERT kolom tidak ada | **Fase 0.1** |
| `addTeacher()` INSERT kolom tidak ada | **Fase 0.1** |
| Tidak ada audit logging | Tambah `_logAudit()` di setiap CRUD (Fase 1.2) |
| Password hardcoded `'madrasah123'` | Generate random 6-digit |
| Tidak ada validasi duplikat NIS/NIP | Cek `SELECT COUNT(*) WHERE nis/nip = ?` sebelum INSERT |
| `fetchEkskulParticipants()` join `siswa_nama` | Sudah ✅ |

### 3.2 Method Baru yang Diperlukan

```dart
// Cek duplikat sebelum INSERT
Future<bool> isNisExists(String nis) async { ... }
Future<bool> isNipExists(String nip) async { ... }

// Reset password user
Future<void> resetPassword(String userId, String newPassword) async { ... }

// Soft delete dengan audit
Future<void> safeDelete(String table, String id, String userId) async {
  await _logAudit(userId: userId, action: 'DELETE', table: table, recordId: id);
  await _d1Service.query("UPDATE $table SET is_active = 0 WHERE id = ?", params: [id]);
}
```

### 3.3 Provider Updates

`master_provider.dart` — tambah provider baru:

```dart
final filteredStudentsProvider = FutureProvider.family<List<Student>, String>((ref, query) async {
  final service = ref.watch(masterServiceProvider);
  return service.searchStudents(query);
});
```

---

## Fase 4 — UI/UX (P2, 2 sprint)

### 4.1 Tema Konsisten
- Semua halaman OP: **hijau** (`#2E7D32`, `#4CAF50`, `#1B5E20`)
- Hapus semua `Color(0xFF2B3674)` (indigo) dari halaman OP
- Hapus semua `Colors.brown` — ganti dengan hijau

### 4.2 Konsistensi Layout
| Elemen | Standarisasi |
|--------|-------------|
| Tombol "Tambah" | Hijau (#2E7D32) dengan icon `Icons.add` |
| Tombol "Edit" | Ikon edit biru, konsisten di semua halaman |
| Tombol "Hapus" | Ikon delete merah, dengan konfirmasi dialog |
| DataTable | `headingRowColor` hijau `.withOpacity(0.1)` |
| Search bar | Posisi kiri atas, konsisten lebar |

### 4.3 State Handling
- Loading: shimmer effect (paket `shimmer`) untuk DataTable
- Empty state: ilustrasi + pesan "Belum ada data" + tombol "Tambah"
- Error: snackbar + tombol "Coba Lagi"
- Success: snackbar hijau + auto-refresh data

### 4.4 Mobile Responsive
- DataTable: horizontal scroll konsisten
- Dialog: full-screen pada mobile
- Tombol aksi: icon-only pada mobile

---

## Fase 5 — Keamanan & Validasi (P2, 1 sprint)

| Item | Detail |
|------|--------|
| **Server-side RBAC** | Worker validasi role OP: hanya boleh akses domain master data, bukan keuangan/nilai |
| **Validasi duplikat** | Cek NIS unik, NIP unik, username unik sebelum INSERT |
| **Soft delete wajib** | Semua DELETE → UPDATE `is_active = 0` + audit log |
| **Password hashing** | Gunakan `sha256` di Flutter sebelum kirim ke worker (sudah ada paket `crypto`) |
| **Anti SQL injection** | Semua query pakai parameter binding ✅ (sudah dilakukan) |

---

## Ringkasan Timeline

```
Fase 0 (P0 — Darurat) ─────────────── 2 hari
  │  0.1 Auto-create akun (siswa + guru)
  │  0.2 Fix tabel audit_log
  │  0.3 Fix pembina ekskul (ID vs nama)
  │
Fase 1 (P1 — Tabel & Model) ───────── 2 hari
  │  1.1 Tabel audit_logs
  │  1.2 Integrasi audit log di service
  │  1.3 Model updates
  │
Fase 2.1-2.4 (P1 — 4 halaman inti) ── 3 sprint (6 hari)
  │  Dashboard, Tahun Ajaran, Jurusan, Guru
  │
Fase 2.5-2.7 (P1 — 3 halaman data) ── 2 sprint (4 hari)
  │  Siswa, Kelas, Mapel
  │
Fase 2.8-2.11 (P2 — 4 halaman) ───── 2 sprint (4 hari)
  │  Ekskul, Bimbel, Peserta Bimbel, Peserta Ekskul
  │
Fase 3 (P2 — Service Layer) ───────── 2 sprint (4 hari)
  │  MasterService improvement, method baru
  │
Fase 4 (P2 — UI/UX) ──────────────── 2 sprint (4 hari)
  │  Tema, layout, state handling, responsive
  │
Fase 5 (P2 — Security) ────────────── 1 sprint (2 hari)
  │  RBAC, validasi, soft delete
```

**Total:** ~26 hari efektif (5-6 minggu)

---

## Daftar File yang Diubah / Dibuat

| Aksi | File | Fase |
|------|------|------|
| Edit | `operator_dashboard_screen.dart` | 0, 2.1, 4 |
| Edit | `operator_master_tahun_ajaran.dart` | 2.2, 4 |
| Edit | `operator_master_jurusan.dart` | 2.3, 4 |
| Edit | `operator_master_guru.dart` | 0, 2.4, 4 |
| Edit | `operator_master_siswa.dart` | 0, 2.5, 4 |
| Edit | `operator_master_kelas.dart` | 2.6, 4 |
| Edit | `operator_master_mapel.dart` | 2.7, 4 |
| Edit | `operator_master_ekskul.dart` | 0, 2.8, 4 |
| Edit | `operator_master_bimbel.dart` | 2.9, 4 |
| Edit | `operator_peserta_bimbel.dart` | 2.10, 4 |
| Edit | `operator_peserta_ekskul.dart` | 2.11, 4 |
| Edit | `services/master_service.dart` | 0, 1, 3 |
| Edit | `models/master_models.dart` | 0, 1 |
| Edit | `core/providers/master_provider.dart` | 3 |
| Edit | `schema_lengkap_d1.sql` | 0, 1 |
| Edit | `worker-api/src/index.js` | 5 |
| Baru | `utils/audit_helper.dart` | 1 |

**Total:** 16 file edit + 1 file baru = **17 file**
