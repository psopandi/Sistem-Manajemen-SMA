# Rencana Perbaikan Modul Wakil Kurikulum (WK)

## Ringkasan

Modul WK mencakup **8 halaman** (Dashboard, Master Akademik, Jadwal Mengajar, Jadwal Ujian, Monitoring Akademik, Rapor, Kenaikan Kelas, Laporan Bimbel) + 3 service layer (AcademicService, ScheduleService, GradingService, PromotionService). WK adalah role dengan **write authority terbesar** setelah SA.

Dokumen ini merinci **~50 item perbaikan** dari temuan audit kode.

---

## Fase 0 — Perbaikan Darurat (P0, 3 hari)

### 0.1 Konsistensi Nama Tabel

Semua query menggunakan nama tabel yang **tidak sesuai dengan schema** `schema_lengkap_d1.sql`. Ini menyebabkan **runtime error** di produksi.

| Kode (Salah) | Schema (Benar) | File Terdampak:Baris |
|--------------|----------------|----------------------|
| `kelas` | `classes` | `wakakur_monitoring_akademik.dart:86-93` |
| `guru` | `teachers` | `wakakur_monitoring_akademik.dart:71-75,87-93` |
| `siswa` | `students` | `wakakur_monitoring_akademik.dart` |
| `jadwal_pelajaran` | `teaching_schedules` | `wakakur_jadwal_mengajar.dart:109-116`, `schedule_service.dart` |
| `nilai_siswa` | `student_grades` | `grading_service.dart` seluruh file |
| `absensi` | `attendance` | `grading_service.dart` seluruh file |
| `rapor` | **tidak ada** | `wakakur_dashboard_screen.dart:90-91` |
| `jadwal_ujian` | `exam_schedules` (ada 2 definisi) | `grading_service.dart` |

**Perbaikan:** Seragamkan SEMUA query ke nama tabel di schema. Untuk `rapor`, buat tabel baru (lihat Fase 1).

### 0.2 Hapus CREATE TABLE dari Flutter

`wakakur_jadwal_ujian.dart:50-72` membuat tabel `exam_schedules` dari kode Flutter. Ini **security risk** karena API Key terekspos.

**Perbaikan:**
1. Pindahkan definisi `exam_schedules` ke `schema_lengkap_d1.sql`
2. Hapus `_ensureTableExists()` dari Flutter
3. Hapus duplikasi definisi di `grading_service.dart`

### 0.3 Hapus Data Mock

| Baris | Mock | Perbaikan |
|-------|------|-----------|
| `wakakur_laporan_bimbel.dart:199` | `(p['student_count'] * 0.85).toInt()` | Query real: `SELECT COUNT(*) FROM bimbel_progress WHERE session_id IN (SELECT id FROM bimbel_sessions WHERE program_id = ?) AND score > 0` |

---

## Fase 1 — Tabel & Model Baru (P1, 2 hari)

### 1.1 Tabel `reports` (Rapor)

```sql
CREATE TABLE IF NOT EXISTS reports (
    id TEXT PRIMARY KEY,
    student_id TEXT NOT NULL,
    semester_id TEXT NOT NULL,
    class_id TEXT NOT NULL,
    subject_scores JSON NOT NULL,       -- snapshot seluruh nilai final
    final_score REAL,
    status TEXT DEFAULT 'draft',        -- draft, published, archived
    generated_by TEXT,
    validated_by TEXT,
    generated_at DATETIME,
    validated_at DATETIME,
    signed_by_km TEXT,
    signed_at DATETIME,
    FOREIGN KEY (student_id) REFERENCES students(id),
    FOREIGN KEY (semester_id) REFERENCES semesters(id),
    FOREIGN KEY (class_id) REFERENCES classes(id)
);
```

### 1.2 Tambah Kolom Status ke Tabel Existing

```sql
ALTER TABLE student_grades ADD COLUMN status TEXT DEFAULT 'draft';
ALTER TABLE student_grades ADD COLUMN submitted_at DATETIME;
ALTER TABLE student_grades ADD COLUMN submitted_by TEXT;
ALTER TABLE student_grades ADD COLUMN workflow_id TEXT;
```

### 1.3 Buat Tabel `workflow_instances` & `workflow_actions`

(Lihat `RENCANA_PERBAIKAN_BERTAHAP.md` Fase 2 — detail tabel sudah ada di dokumen tersebut)

### 1.4 Model `Rapor` Baru di Dart

File baru: `lib/features/academic_config/models/report_models.dart`

```dart
class Report {
  final String id;
  final String studentId;
  final String semesterId;
  final String classId;
  final Map<String, double> subjectScores;
  final double finalScore;
  final String status;        // draft, published, archived
  final String? generatedBy;
  final String? validatedBy;
  final DateTime? generatedAt;
  final DateTime? validatedAt;

  // fromJson, toJson
}
```

---

## Fase 2 — Perbaikan Per Halaman (P1, 5 sprint)

### 2.1 Dashboard Kurikulum (`wakakur_dashboard_screen.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| D1 | 90-91 | `SELECT COUNT(*) FROM rapor` — tabel tidak ada | Ganti query ke `reports` (tabel baru) | 0.5 hari |
| D2 | 92 | `jadwal_pelajaran` — nama salah | Ganti ke `teaching_schedules` | 0.5 hari |
| D3 | 108-121 | "Progress Rapor" = `COUNT(*)` bukan persentase | Query: `SELECT ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM students WHERE is_active = 1), 0) FROM reports WHERE semester_id = ?` | 0.5 hari |
| D4 | 169-172 | Data hanya di-init sekali | Tambah `RefreshIndicator` + `Timer.periodic` 60 detik | 0.5 hari |
| D5 | 63-64, 96 | Warna `#2B3674` | Ganti ke `Color(0xFF2E7D32)` konsisten tema hijau | 0.25 hari |
| D6 | 253-258 | Tombol "Validasi Massal" di toolbar tidak berfungsi | Hapus atau implementasi navigasi ke Master Akademik | 0.25 hari |
| D7 | 287-361 | Card "Kendali Akademik" dekoratif | Ganti dengan data ringkasan: jumlah pending approval, jumlah rapor perlu validasi | 1 hari |

### 2.2 Master Akademik (`wakakur_master_akademik.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| M1 | 63 | Warna `#2B3674` | Ganti ke `#2E7D32` | 0.25 hari |
| M2 | 112-132 | Daftar jurusan read-only | Tambah dialog tambah/edit jurusan (CRUD lengkap) | 1 hari |
| M3 | 154-170 | Status validasi tanpa info actor/waktu | Tampilkan `validatedBy` + `validatedAt` dari tabel `semesters` | 0.5 hari |
| M4 | - | Tidak ada manajemen tahun ajaran | Tambah tab/section untuk CRUD `academic_years` | 1 hari |
| M5 | 18-19 | `yearName` bisa null | Tambah null safety: `s.yearName ?? '-'` | 0.25 hari |
| M6 | - | Tidak bisa set semester aktif | Tambah tombol "Set Aktif" per semester | 0.5 hari |

### 2.3 Jadwal Mengajar (`wakakur_jadwal_mengajar.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| J1 | 109-116 | `jadwal_pelajaran` — nama tabel | Ganti ke `teaching_schedules` di `saveSchedule()` | 0.5 hari |
| J2 | 86-98 | Validasi bentrok hanya cek slot sama | Tambah deteksi bentrok waktu tumpang tindih (cek `start_time < other_end_time AND end_time > other_start_time`) | 1.5 hari |
| J3 | - | Tidak ada undo/konfirmasi pada `_removePlotting` | Tambah konfirmasi dialog sebelum hapus | 0.5 hari |
| J4 | - | Tidak ada tampilan jadwal per guru | Tambah tab "Jadwal Guru" — filter by guru, tampilkan jadwal mingguan | 2 hari |
| J5 | - | Tidak ada export Excel | Tambah tombol export ke Excel (paket `excel`) | 1 hari |

### 2.4 Jadwal Ujian (`wakakur_jadwal_ujian.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| U1 | 50-72 | CREATE TABLE di Flutter | **Hapus** — pindah ke schema SQL (lihat Fase 0.2) | 0.5 hari |
| U2 | 74-96 | Semua mapel pakai pengawas yang sama | Implementasi mapping terpisah: `SELECT t.nama, sub.nama FROM teachers t CROSS JOIN subjects sub` — atau dropdown per mapel | 1.5 hari |
| U3 | 134-135 | `exam_name` dari DB overrides user | Prioritaskan input user: `_examNameController.text = row['exam_name'] ?? _examNameController.text` | 0.5 hari |
| U4 | 157-162 | Parsing key split `_` rawan error | Ganti delimiter: pakai `|` atau simpan sebagai JSON `{"date":"...", "session":..., "room":"..."}` | 1 hari |
| U5 | - | Tidak ada filter kelas per hari | Tambah dropdown kelas untuk filter tampilan grid | 0.5 hari |
| U6 | - | Tidak ada template jadwal | Tambah fitur "Duplikasi dari ujian sebelumnya" | 1.5 hari |

### 2.5 Monitoring Akademik (`wakakur_monitoring_akademik.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| N1 | 13 | `_selectedSemester` hardcoded | Ambil dari `semestersProvider` seperti halaman lain | 0.5 hari |
| N2 | 86-93 | Query `kelas` LEFT JOIN `teachers` — tabel `kelas` tidak ada | Ganti ke `classes` dan `teachers` | 0.25 hari |
| N3 | - | Tidak ada tombol "Ingatkan Guru" yang real | Implementasi INSERT ke tabel `notifications` (Fase 4 RPB) | 1 hari |
| N4 | - | Tidak ada drill-down detail | Tap baris → lihat detail nilai per siswa di kelas-mapel tersebut | 2 hari |
| N5 | - | Tidak ada export monitoring | Tambah export Excel: rekap progress per kelas | 1 hari |

### 2.6 Rapor (`wakakur_rapor.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| R1 | 242-268 | Generate rapor hanya simulasi | Implementasi: query `student_grades WHERE status = 'approved'` → hitung final score → INSERT ke `reports` | 2 hari |
| R2 | 321 | "Tidak ada rapor yang menunggu validasi" selalu tampil | Query `SELECT FROM reports WHERE status = 'draft' AND validated_by IS NULL` | 0.5 hari |
| R3 | 313 | Tombol "Validasi Semua yang Siap" disabled | Implementasi: UPDATE `reports SET status = 'published', validated_by = ?, validated_at = NOW()` | 1 hari |
| R4 | - | Tidak ada preview rapor per siswa | Dari daftar rapor draft → tap → lihat preview PDF | 2 hari |
| R5 | - | Leger nilai: rata-rata belum akurat | Implementasi weighted average (UH=20%, PTS=30%, PAS=50%) | 1 hari |
| R6 | 270-298 | `_syncData()` hanya simulasi | Implementasi: sync data dari `student_grades` ke cache `reports` | 1 hari |
| R7 | - | Tidak ada filter kelas/tahun pada leger | Tambah dropdown filter | 0.5 hari |

### 2.7 Kenaikan Kelas (`wakakur_kenaikan.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| K1 | 562-567 | `last_class_name` hardcoded 'Kelas XII' | Query: `SELECT nama FROM classes WHERE id = (SELECT class_id FROM students WHERE id = ?)` | 0.5 hari |
| K2 | 639-643 | Tombol "Lihat Riwayat" kosong | Implementasi: show riwayat semester + nilai akhir per mapel | 2 hari |
| K3 | 128-135 | Fallback kriteria hardcoded | Hanya tampilkan fallback jika DB error — tambah retry mekanisme | 0.5 hari |
| K4 | - | Tidak ada undo eksekusi | Tambah log `promotion_history` + tombol rollback (dalam 24 jam) | 2 hari |
| K5 | - | Tidak ada export daftar siswa naik/tidak naik | Export Excel daftar evaluasi | 1 hari |

### 2.8 Laporan Bimbel (`wakakur_laporan_bimbel.dart`)

| ID | Baris | Masalah | Perbaikan | Estimasi |
|----|-------|---------|-----------|----------|
| B1 | 199 | Kehadiran siswa di-mock 85% | Query real dari `bimbel_progress` | 1 hari |
| B2 | 57-59 | Warna `#2B3674` | Ganti ke `#2E7D32` | 0.25 hari |
| B3 | - | Tidak ada filter program bimbel | Tambah dropdown filter program | 0.5 hari |
| B4 | - | Tidak ada detail per program | Tap card → halaman detail: daftar peserta + nilai + kehadiran | 2 hari |

---

## Fase 3 — Workflow Akademik (P1, 3 sprint)

Lihat detail lengkap di `RENCANA_PERBAIKAN_BERTAHAP.md` Fase 2 + 3.

### 3.1 GM Submit → WK Approve Nilai

**Flow:**
1. GM input nilai → simpan `student_grades.status = 'draft'`
2. GM tap "Ajukan Validasi" → INSERT `workflow_instances` → `status = 'pending'`
3. WK buka screen `wk_pending_approvals_screen.dart` (baru)
4. WK lihat list pending + detail nilai per siswa
5. WK Approve → `student_grades.status = 'approved'`, `workflow_instances.status = 'completed'`
6. WK Reject → `student_grades.status = 'draft'`, kembali ke GM

**File baru:** `wk_pending_approvals_screen.dart`

### 3.2 Validasi Rapor + Publish

**Flow:**
1. WK generate rapor → INSERT `reports (status='draft')`
2. WK tap "Validasi" → `reports.status = 'published'`, `reports.validated_by = user_id`
3. Notifikasi ke KM & OT
4. Lock `student_grades` — worker blokir UPDATE jika `reports.status = 'published'`

### 3.3 Tabel Workflow

Lihat `RENCANA_PERBAIKAN_BERTAHAP.md` section 2.1 untuk DDL lengkap.

---

## Fase 4 — Perbaikan Service Layer (P2, 2 sprint)

### 4.1 AcademicService

| Masalah | Perbaikan |
|---------|-----------|
| Query `semesters` JOIN `academic_years` tapi `tahun` kolom mungkin tidak ada | Gunakan `year_name` sesuai schema: `SELECT s.*, ay.year_name as tahun_ajaran_nama FROM semesters s LEFT JOIN academic_years ay ON s.tahun_ajaran_id = ay.id` |
| `_getFallbackFromAcademicYears()` pake `tahun` → ganti jadi `year_name` | Sesuaikan dengan schema |
| `validateSemester()` fallback ke `academic_years` jika `semesters` gagal | Hapus fallback — `semesters` sudah ada di schema |

### 4.2 ScheduleService

| Masalah | Perbaikan |
|---------|-----------|
| Semua query ke `jadwal_pelajaran` | Ganti ke `teaching_schedules` |
| `getClassesByLevel` LIKE `$level%` | Ganti filter: `WHERE level = ?` jika ada kolom `level` atau parse nama kelas |
| `saveSchedule()` ON CONFLICT | Sesuaikan constraint: `UNIQUE(academic_year_id, class_id, time_slot_id)` |
| `getSchedules()` JOIN `time_slots` on `ts.time_slot_id = t.id` | Sesuaikan foreign key: `teaching_schedules.time_slot_id REFERENCES time_slots.id` |

### 4.3 GradingService

| Masalah | Perbaikan |
|---------|-----------|
| Semua query ke `nilai_siswa` | Ganti ke `student_grades` |
| Semua query ke `absensi` | Ganti ke `attendance` |
| Semua query ke `jadwal_ujian` | Ganti ke `exam_schedules` |
| `upsertGrade()` ON CONFLICT | Sesuaikan constraint: `UNIQUE(student_id, subject_id, semester_id, type)` |
| Tidak ada filter status | Tambah `WHERE status IN ('approved', 'published')` untuk view OT/KM |

### 4.4 PromotionService

| Masalah | Perbaikan |
|---------|-----------|
| SQL `students` sudah benar ✅ | Tidak perlu perubahan |
| `executeMassPromotion()` hardcoded 'Kelas XII' | Ambil dari `classes.nama` |
| Tidak ada insert ke `promotion_history` | Tambah INSERT log |

---

## Fase 5 — UI/UX (P2, 2 sprint)

### 5.1 Tema Konsisten
- Semua halaman WK: **hijau** (`#2E7D32`, `#4CAF50`, `#1B5E20`)
- Hapus semua `Color(0xFF2B3674)` (indigo) dari halaman WK

### 5.2 Pull-to-Refresh
- Tambah `RefreshIndicator` ke semua halaman yang belum punya:
  - Dashboard kurikulum
  - Master akademik
  - Monitoring akademik
  - Rapor
  - Laporan bimbel

### 5.3 Loading & Error State
- Semua halaman: implementasi `Shimmer` effect untuk loading
- Error: tampilkan tombol "Coba Lagi" + pesan error yang user-friendly

### 5.4 Navigasi
- Breadcrumb: `Dashboard > Master Akademik > Semester`
- Back button konsisten di semua halaman detail

---

## Fase 6 — Keamanan & Audit (P2, 1 sprint)

| Item | Detail |
|------|--------|
| **RBAC enforcement** | Worker validasi role WK: hanya boleh akses domain akademik, bukan keuangan |
| **Audit log** | Catat setiap validasi semester, plotting jadwal, approve/reject nilai |
| **Anti double-approve** | Cek `workflow_instances.status` sebelum approve |
| **Validate input** | Cek bentrok jadwal di server-side (tidak hanya client-side) |

---

## Ringkasan Timelines

```
Fase 0 (P0 — Darurat) ───────────────── 3 hari
  │  0.1 Konsistensi nama tabel
  │  0.2 Hapus CREATE TABLE di Flutter
  │  0.3 Hapus data mock
  │
Fase 1 (P1 — Tabel & Model) ─────────── 2 hari
  │  1.1 Tabel reports
  │  1.2 Kolom status di student_grades
  │  1.3 Workflow engine tables
  │  1.4 Model Dart baru
  │
Fase 2.1-2.4 (P1 — 4 Halaman utama) ── 4 sprint (8 hari)
  │  Dashboard, Master, Jadwal, Ujian
  │
Fase 2.5-2.8 (P1 — 4 Halaman lanjutan) ─ 3 sprint (6 hari)
  │  Monitoring, Rapor, Kenaikan, Bimbel
  │
Fase 3 (P1 — Workflow Akademik) ────── 3 sprint (6 hari)
  │  GM→WK approval, validasi rapor, publish
  │
Fase 4 (P2 — Service Layer) ────────── 2 sprint (4 hari)
  │  AcademicService, ScheduleService, GradingService, PromotionService
  │
Fase 5 (P2 — UI/UX) ───────────────── 2 sprint (4 hari)
  │  Tema, refresh, loading, navigasi
  │
Fase 6 (P2 — Security) ────────────── 1 sprint (2 hari)
  │  RBAC enforcement, audit log
```

**Total:** ~35 hari efektif (7 minggu)

---

## Daftar File yang Diubah / Dibuat

| Aksi | File | Fase |
|------|------|------|
| Edit | `wakakur_dashboard_screen.dart` | 0, 2.1, 5 |
| Edit | `wakakur_master_akademik.dart` | 0, 2.2, 5 |
| Edit | `wakakur_jadwal_mengajar.dart` | 0, 2.3 |
| Edit | `wakakur_jadwal_ujian.dart` | 0, 2.4 |
| Edit | `wakakur_monitoring_akademik.dart` | 0, 2.5 |
| Edit | `wakakur_rapor.dart` | 0, 2.6 |
| Edit | `wakakur_kenaikan.dart` | 0, 2.7 |
| Edit | `wakakur_laporan_bimbel.dart` | 0, 2.8 |
| Edit | `services/academic_service.dart` | 0, 4.1 |
| Edit | `services/schedule_service.dart` | 0, 4.2 |
| Edit | `services/grading_service.dart` | 0, 4.3 |
| Edit | `services/promotion_service.dart` | 0, 4.4 |
| Edit | `models/academic_models.dart` | 1.4 |
| Edit | `core/providers/academic_provider.dart` | 4 |
| Edit | `teacher/services/bimbel_service.dart` | 2.8 |
| Edit | `schema_lengkap_d1.sql` | 0, 1 |
| Edit | `worker-api/src/index.js` | 6 |
| Edit | `shared/widgets/shared_sidebar.dart` | 5 |
| Edit | `shared/widgets/shared_top_bar.dart` | 5 |
| Baru | `models/report_models.dart` | 1.4 |
| Baru | `wk_pending_approvals_screen.dart` | 3 |
| Baru | `wk_detail_monitoring_screen.dart` | 2.5 |
| Baru | `detail_program_bimbel_screen.dart` | 2.8 |
| Baru | `models/workflow_models.dart` | 3 |
| Baru | `services/workflow_service.dart` | 3 |

**Total:** 16 file edit + 5 file baru = **21 file**
