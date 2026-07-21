# RENCANA PERBAIKAN BERTAHAP — MODUL ORANG TUA (OT)
**Sistem Informasi Madrasah**
Berdasarkan `docs/ANALISIS_OT.md` (25 temuan: 5 P0, 8 P1, 12 P2)

---

## STRATEGI

| Fase | Fokus | Estimated Days | Temuan |
|---|---|---|---|
| **Fase 1** | Schema & Query Alignment | 3 hari | 4 P0 + 1 P1 |
| **Fase 2** | Data Integrity & Security | 3 hari | 1 P0 + 2 P1 |
| **Fase 3** | Functional Completeness | 4 hari | 4 P1 + 1 P2 |
| **Fase 4** | UI/UX Consistency & Code Cleanup | 2 hari | 2 P1 + 8 P2 |
| **Fase 5** | Testing & Documentation | 2 hari | 2 P2 |
| **Total** | | **14 hari** | **25 temuan** |

---

## FASE 1: SCHEMA & QUERY ALIGNMENT (Hari 1–3)

### Tujuan
Memperbaiki semua mismatched table/column names agar query tidak gagal di D1.

### Task 1.1 — Ganti `absensi` → `attendance` di `parent_service.dart`
- **File**: `parent_service.dart:39`
- **Before**: `SELECT * FROM absensi WHERE siswa_id = ? AND tanggal = ?`
- **After**: `SELECT * FROM attendance WHERE student_id = ? AND date = ?`
- **Files affected**: 1
- **Est**: 0.5 hari

### Task 1.2 — Ganti `nilai_siswa` → `student_grades` + sesuaikan kolom
- **File**: `parent_service.dart:96-104`
- **Before**: `FROM nilai_siswa sg JOIN subjects sub ON sg.mapel_id = sub.id`
- **After**: `FROM student_grades sg JOIN subjects sub ON sg.subject_id = sub.id`
- Kolom: `sg.mapel_id` → `sg.subject_id`, `sg.siswa_id` → `sg.student_id`
- **Files affected**: 1 (+ downstream di `parent_submenus_screen.dart` dan `parent_akademik_screen.dart`)
  - `parent_submenus_screen.dart:54-56`: `grade['mapel']?['nama']` → `grade['mapel_nama']`, `grade['skor']` → `grade['score']`, `grade['kategori']` → `grade['type']`
  - `parent_akademik_screen.dart:101`: `g['jenis_ujian']` → `g['type']`
- **Est**: 1 hari

### Task 1.3 — Ganti `jadwal_pelajaran` + kolom lawas → `teaching_schedules` + kolom kanonik
- **File**: `parent_service.dart:110-123` and `:181-188`
- **Before**: `FROM jadwal_pelajaran ts JOIN students stu ON ts.kelas_id = stu.kelas_id JOIN subjects sub ON ts.mapel_id = sub.id JOIN teachers t ON ts.guru_id = t.id`
- **After**: `FROM teaching_schedules ts JOIN students stu ON ts.class_id = stu.class_id JOIN subjects sub ON ts.subject_id = sub.id JOIN teachers t ON ts.teacher_id = t.id`
- **Files affected**: 1
- **Est**: 0.5 hari

### Task 1.4 — Tambahkan tabel keuangan ke schema kanonik
- **File**: `schema_lengkap_d1.sql` (atau schema migration terpisah)
- Tabel yang perlu ditambahkan:
  ```sql
  CREATE TABLE IF NOT EXISTS pembayaran_spp (
    id TEXT PRIMARY KEY,
    siswa_id TEXT,
    bulan TEXT,
    jumlah REAL,
    tanggal_bayar TEXT,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
  );

  CREATE TABLE IF NOT EXISTS biaya_lainnya (
    id TEXT PRIMARY KEY,
    siswa_id TEXT,
    name TEXT,
    amount REAL,
    status TEXT DEFAULT 'belum_bayar',
    tenggat_waktu TEXT,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
  );

  CREATE TABLE IF NOT EXISTS tabungan (
    id TEXT PRIMARY KEY,
    siswa_id TEXT,
    jenis TEXT CHECK (jenis IN ('setor', 'tarik')),
    jumlah REAL,
    tanggal TEXT DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
  );
  ```
- **Files affected**: 1 + `parent_service.dart` (namespace adjustment)
- **Est**: 0.5 hari

### Task 1.5 — Hapus duplikasi import
- `parent_service.dart:2,4`: hapus duplikat `import 'package:flutter/foundation.dart'`
- `parent_bimbel_screen.dart:2,4,6`: hapus 2 duplikat, sisakan 1
- **Files affected**: 2
- **Est**: 0.25 hari (dikerjakan bersamaan task lain)

---

## FASE 2: DATA INTEGRITY & SECURITY (Hari 4–6)

### Tujuan
Menegakkan read-only contract OT, memperbaiki linking orang tua ↔ anak, dan konsolidasi akses data.

### Task 2.1 — Hapus kemampuan write profile photo OT
- **File**: `parent_dashboard_screen.dart:474-503`
- **Action**: Buang method `_pickAndUploadProfile` dan `FloatingActionButton` pemicunya (line 539-543)
- **Rationale**: OT WRITE AUTHORITY = NONE per SINKRONISASI DATA & ROLE.md. Fitur upload foto profil adalah operasi write ke `users` table.
- **Alternative**: Jika upload foto tetap diperlukan, buat API endpoint khusus yang memvalidasi:
  1. User adalah OT
  2. Hanya bisa update `profile_url` miliknya sendiri
  3. Butuh approval WK/OP
- **Files affected**: 1
- **Est**: 0.5 hari

### Task 2.2 — Buat tabel `parent_students` untuk parent-child linking
- **File**: `schema_lengkap_d1.sql` (migration baru)
- Tambah tabel:
  ```sql
  CREATE TABLE IF NOT EXISTS parent_students (
    id TEXT PRIMARY KEY,
    parent_user_id TEXT NOT NULL,
    student_id TEXT NOT NULL,
    relationship TEXT DEFAULT 'wali',
    FOREIGN KEY (parent_user_id) REFERENCES users(id),
    FOREIGN KEY (student_id) REFERENCES students(id),
    UNIQUE(parent_user_id, student_id)
  );
  ```
- **File**: `parent_service.dart:12-22` — ubah query profil:
  ```sql
  SELECT u.id, u.full_name as name, s.id as student_id, s.nis,
         s.nama as student_name, c.nama as class_name, c.id as class_id,
         t.nama as teacher_name
  FROM users u
  JOIN parent_students ps ON u.id = ps.parent_user_id
  JOIN students s ON ps.student_id = s.id
  LEFT JOIN classes c ON s.kelas_id = c.id
  LEFT JOIN teachers t ON c.teacher_id = t.id
  WHERE u.id = ?
  LIMIT 1
  ```
- Hapus `OR u.nis_nip = s.nis` fallback.
- **Files affected**: 2 (schema + service)
- **Est**: 1 hari

### Task 2.3 — Pindahkan direct D1Service query ke ParentService
- **File**: `parent_keuangan_screen.dart:186-196` → pindahkan `_loadFiscalInfo` ke `ParentService` sebagai method `getFiscalMonths()`
- **File**: `parent_exam_schedule_screen.dart:28-31` → pindahkan query exam ke `ParentService` sebagai method `getExamSchedules(classLevel)`
- **Files affected**: 3 (service + 2 screens)
- **Est**: 0.5 hari

### Task 2.4 — Validasi data saat login OT
- **Action**: Di `parent_dashboard_screen.dart:_initDashboard()`, jika `getParentDashboardProfile` return null:
  - Tampilkan pesan error khusus: "Akun orang tua belum terhubung dengan data siswa. Hubungi operator madrasah."
  - Sembunyikan menu yang membutuhkan `_profile`
- **Files affected**: 1
- **Est**: 0.5 hari

---

## FASE 3: FUNCTIONAL COMPLETENESS (Hari 7–10)

### Tujuan
Menutup gap fungsional: rapor, absensi, perbaikan data access.

### Task 3.1 — Implementasi screen Rapor per Semester
- **New file**: `lib/features/parent/presentation/parent_rapor_screen.dart`
- Query: Tampilkan data rapor dari `student_grades` per semester yang sudah divalidasi WK
- Tampilkan: daftar mapel + nilai, rata-rata, status KKM
- Integrasikan dengan:
  - `ParentAkademikScreen` → tambah tab ke-4 "Rapor"
  - `parent_submenus_screen.dart` → ganti placeholder `ParentAkademikRaporScreen`
- **Files affected**: 3 (1 new + 2 existing)
- **Est**: 1.5 hari

### Task 3.2 — Implementasi riwayat absensi per semester
- **File**: `parent_akademik_screen.dart:116-127`
- Ganti placeholder dengan query ke `attendance`:
  ```dart
  Future<List<Map<String, dynamic>>> getStudentAttendanceHistory(String studentId) async {
    final results = await _d1Service.query(
      "SELECT date, status, notes FROM attendance WHERE student_id = ? ORDER BY date DESC",
      params: [studentId],
    );
    return List<Map<String, dynamic>>.from(results);
  }
  ```
- Tampilkan dalam bentuk tabel/kalender dengan legenda warna (hijau=hadir, kuning=izin, merah=alpha, biru=sakit)
- **Files affected**: 2 (service + screen)
- **Est**: 1 hari

### Task 3.3 — Perbaiki nested access bug di submenus screen
- **File**: `parent_submenus_screen.dart:127-128`
- **Before**: `_programs[index]['program_bimbel']['guru']['nama']`
- **After**: `_programs[index]['program_name']` dan `_programs[index]['teacher_name']`
- **Files affected**: 1
- **Est**: 0.25 hari

### Task 3.4 — Hapus alias `getStudentBimbelPrograms`
- **File**: `parent_service.dart:271-272`
- **Action**: Hapus method alias. Ganti pemanggil di `parent_submenus_screen.dart:105` dari `getStudentBimbelPrograms()` menjadi `getStudentBimbelDetail()`
- **Files affected**: 2
- **Est**: 0.25 hari

### Task 3.5 — Hapus temporary wrapper `_fetchHistoryFromD1`
- **File**: `parent_tabungan_screen.dart:47-49`
- **Action**: Panggil `_service.getStudentSavingsHistory()` langsung di `_loadData`
- **Files affected**: 1
- **Est**: 0.25 hari

### Task 3.6 — Pindahkan screen definisi dari submenus ke presentation/
- **Action**:
  - Buat `parent_rapor_screen.dart` (Task 3.1)
  - Pindahkan `ParentBimbelProgramScreen`, `ParentAkademikNilaiScreen` ke file sendiri di `presentation/`
  - `parent_submenus_screen.dart` hanya berisi navigasi, bukan definisi screen
- **Files affected**: 5
- **Est**: 0.75 hari

---

## FASE 4: UI/UX CONSISTENCY & CODE CLEANUP (Hari 11–12)

### Tujuan
Unifikasi tema, hapus dead code, tambah error handling, loading states.

### Task 4.1 — Unifikasi tema warna OT
- **Action**: Tetapkan 1 warna tematik: **deepPurple** (`Color(0xFF6A1B9A)`)
- Ubah semua AppBar, TabBar, accent colors di:
  - `parent_dashboard_screen.dart`: `_primaryGreen` → deepPurple
  - `parent_akademik_screen.dart`: blue/deepOrange → deepPurple
  - `parent_bimbel_screen.dart`: teal → deepPurple
  - `parent_exam_schedule_screen.dart`: orange → deepPurple
  - `parent_jadwal_widget.dart`: deepOrange → deepPurple
  - `parent_materi_screen.dart`: purple.shade700 → deepPurple konsisten
  - `parent_tabungan_screen.dart`: blue → deepPurple
- **Files affected**: 7
- **Est**: 1 hari

### Task 4.2 — Buang dead code
- **File**: `parent_dashboard_screen.dart:603-616`: hapus `_buildInfoLabel`
- **File**: `parent_dashboard_screen.dart:618-629`: hapus `_showComingSoon` atau gunakan untuk placeholder
- **Files affected**: 1
- **Est**: 0.25 hari

### Task 4.3 — Tambah error handling + loading indicator
- **File**: `parent_dashboard_screen.dart:54-77`: tambah try-catch per Future, tampilkan snackbar
- **File**: `parent_akademik_screen.dart:34-43`: tampilkan snackbar error
- **File**: `parent_keuangan_screen.dart:38-40`: tampilkan snackbar error
- **File**: `parent_bimbel_screen.dart:53-55`: tampilkan snackbar error
- **File**: `parent_dashboard_screen.dart:474-503`: tambah loading overlay saat upload foto
- **Files affected**: 4
- **Est**: 0.5 hari

### Task 4.4 — Gunakan Provider untuk service instances
- **File**: `parent_jadwal_widget.dart:17-18`: ganti `ScheduleService()` dan `AcademicService()` dengan provider/riverpod
- **Files affected**: 1
- **Est**: 0.25 hari

### Task 4.5 — Rename `parent_submenus_screen.dart`
- **Action**: Rename ke `parent_sub_screens.dart` atau pecah per functional screen
- **Files affected**: 1 (+ update import di `parent_dashboard_screen.dart:10`)
- **Est**: 0.25 hari

---

## FASE 5: TESTING & DOCUMENTATION (Hari 13–14)

### Tujuan
Test coverage, pagination, dan dokumentasi.

### Task 5.1 — Tambah pagination/limit untuk list data
- **Action**: Tambahkan parameter `limit` (default 50) dan `offset` ke semua method di `ParentService` yang return list:
  - `getStudentFinances`, `getStudentSavingsHistory`, `getStudentGrades`, `getChildMateri`, `getChildTugas`, `fetchChildSchedule`
- **Files affected**: 1 (service) + 7 screens (add ScrollController + loadMore)
- **Est**: 1 hari

### Task 5.2 — Tulis unit test untuk ParentService
- **New file**: `test/parent/parent_service_test.dart`
- Test cases:
  - Query mapping benar (table/column names match canonical schema)
  - Error handling tidak crash
  - Null safety
- **Est**: 0.5 hari

### Task 5.3 — Tulis widget test untuk screens kritis
- **New file**: `test/parent/parent_dashboard_test.dart`
- Test: `ParentDashboardScreen` render tanpa crash
- **Est**: 0.5 hari

---

## TOTAL ESTIMASI: 14 HARI KERJA

| Fase | Hari | Biaya Relatif |
|---|---|---|
| Fase 1: Schema & Query Alignment | 3 | 30% |
| Fase 2: Data Integrity & Security | 3 | 25% |
| Fase 3: Functional Completeness | 4 | 25% |
| Fase 4: UI/UX & Cleanup | 2 | 12% |
| Fase 5: Testing | 2 | 8% |

---

## DEPENDENCY GRAPH

```
Fase 1 ──► Fase 2 ──► Fase 3 ──► Fase 4 ──► Fase 5
  │                                          ▲
  └── Task 1.5 (duplicate import) ───────────┘
  └── Task 1.4 (schema migration) ──► Fase 2 Task 2.2

Fase 3 Task 3.6 ──► Fase 4 Task 4.5 (rename)

Fase 3 Task 3.4, 3.5 (trivial) ──► dapat dikerjakan paralel
```

---

## PRIORITAS EKSEKUSI

1. **Fase 1 dulu** — tanpa ini, query OT sama sekali tidak jalan ke D1
2. **Fase 2** — keamanan akses (write violation) harus segera ditutup
3. **Fase 3** — gap fungsional (rapor, absensi) adalah nilai utama OT
4. **Fase 4** — polish setelah fungsional benar
5. **Fase 5** — testing untuk mencegah regresi setelah semua perubahan
