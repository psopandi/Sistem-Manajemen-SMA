# Analisis & Audit Modul Guru Mapel (GM)

## Informasi Umum

| Item | Detail |
|------|--------|
| **Kode Role** | `GM` |
| **Route** | `/guru` (non-WK), `/guru/wali-kelas` (Wali Kelas) |
| **Dashboard** | `teacher_dashboard_screen.dart` (779 baris) |
| **Jumlah Halaman (GM)** | 7 (Dashboard, Jadwal, Absensi, Nilai, Materi, Exam Proctoring + 2 Wali Kelas) |
| **Jumlah Halaman (Wali Kelas)** | 2 tambahan (Rekap Kelas, Data Siswa) |
| **Service** | 2 file (`teacher_service.dart` 63 baris, `wali_kelas_service.dart` 105 baris) |
| **Model** | 1 file (`teacher_models.dart`, 96 baris) |
| **Total LOC (GM core)** | ~2.200 baris |

> **Catatan:** File `bimbel_*` di `lib/features/teacher/` adalah milik role **GB (Guru Bimbel)** dan dianalisis terpisah.

---

## Ringkasan Temuan

| Kategori | Jumlah | P0 | P1 | P2 |
|----------|--------|----|----|----|
| Bug & Data Integrity | 5 | 3 | 1 | 1 |
| Simulasi / Placeholder | 4 | 2 | 2 | 0 |
| Schema & Query | 4 | 0 | 3 | 1 |
| UI/UX & Tema | 5 | 0 | 1 | 4 |
| Best Practice | 5 | 0 | 2 | 3 |
| **TOTAL** | **23** | **5** | **9** | **9** |

---

## Per File

---

### 1. Dashboard (`teacher_dashboard_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| TD1 | 45-49 | P2 | Warna tema dashboard sudah hijau ✅ (konsisten) | — |
| TD2 | 248 | P2 | Teks badge "Wali Kelas" warna `Color(0xFF1B5E20)` di atas background kuning — kontras kurang | Ganti ke `Colors.white` atau `Colors.black87` |
| TD3 | 269-275 | P2 | "Sesi Mengajar Hari Ini" menampilkan `_schedules.length` — tapi ini **semua jadwal**, bukan hanya hari ini | Filter `_schedules` untuk hari ini (`DateTime.now()` → day name) |
| TD4 | 314-338 | P1 | Grid menu icon — saat tap "Absensi Siswa" atau "Penilaian Siswa", selalu pakai `_schedules.first.classId` — **tidak ada pilihan kelas**. Guru dengan >1 kelas tidak bisa memilih kelas mana yang akan diisi | Tambah dialog pilih kelas/jadwal sebelum masuk ke screen absensi/nilai |
| TD5 | 406-408 | P1 | Sama seperti TD4 — `_schedules.first.classId` hardcoded | — |
| TD6 | 765-777 | P2 | **Dead code**: `_buildInfoLabel(String label)` — method tidak pernah dipanggil | Hapus |
| TD7 | 93 | P2 | `appBar` only shown when `_currentIndex == 0` — tab lain (Jadwal, Info, Akun) tidak punya AppBar, menyebabkan navigasi back tidak konsisten | Konsistenkan AppBar di semua tab |

### 2. Service Layer (`teacher_service.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| TS1 | 2, 4 | P2 | **Duplicate import**: `package:flutter/foundation.dart` diimpor 2x | Hapus duplikat (baris 4) |
| TS2 | 12-19 | P1 | Query `fetchScheduleByTeacher` **tidak filter semester** — mengembalikan semua jadwal dari semua tahun ajaran | Tambah JOIN ke `semester` atau filter `WHERE semester_id = ?` |
| TS3 | 12-18 | P1 | **Nama tabel tidak konsisten**: `FROM jadwal_pelajaran` (Indonesia) vs `teaching_schedules` di schema D1. Juga `guru_id`, `kelas_id`, `mapel_id` vs `teacher_id`, `class_id`, `subject_id` | Seragamkan: `FROM teaching_schedules ts JOIN classes c ON ts.class_id = c.id JOIN subjects s ON ts.subject_id = s.id JOIN time_slots t ON ts.time_slot_id = t.id WHERE ts.teacher_id = ?` |
| TS4 | 31 | P1 | Query profil: `SELECT id, nip, nama, is_wali_kelas FROM teachers WHERE user_id = ?` — field `nama` tidak ada di tabel `teachers` (schema pakai `name`) | Ganti `nama` → `name`, atau `full_name` |
| TS5 | 43 | P2 | `fetchStudentsByClass`: filter `status = 'active'` — kolom `status` tidak ada di tabel `students` (schema pakai `is_active`) | Ganti ke `WHERE kelas_id = ? AND is_active = 1` |

### 3. Wali Kelas Service (`wali_kelas_service.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| WK1 | 21 | P1 | Query `fetchWaliKelasClass`: `SELECT id, name as nama FROM classes WHERE teacher_id = ?` — benar ✅ (sudah pakai `name` dan `teacher_id`) | — |
| WK2 | 31-38 | P1 | `fetchStudentsWithParents`: JOIN `student_parents` dan `parents` — tabel ini **tidak ada di schema D1** (query akan runtime error) | Cek schema: mungkin tabel bernama `student_parents` dan `parents` memang ada. Jika tidak, ganti JOIN ke `users` dengan role OT |
| WK3 | 51-57 | P1 | `fetchClassGradesRecap`: JOIN `student_grades` — cek apakah tabel ini ada di schema. Juga query ambil **semua nilai tanpa filter semester** | Tambah filter `semester_id` |
| WK4 | 67-72 | P1 | `fetchClassAttendanceRecap`: JOIN `attendance` — cek apakah tabel `attendance` ada. Juga ambil **semua data tanpa filter** | Tambah filter bulan/semester |
| WK5 | 82-88 | P2 | `fetchClassNotes`: JOIN `development_notes` dan `teachers` — field `name` di teachers ✅. Tapi query `dn.*` bisa ambil terlalu banyak data | Select spesifik: `dn.id, dn.category, dn.note, dn.created_at, t.name as teacher_name` |
| WK6 | 96-103 | P2 | `addClassNote`: INSERT tanpa `id` — `development_notes` harusnya punya `id TEXT PRIMARY KEY` | Generate ID: `note_${DateTime.now().millisecondsSinceEpoch}` |

### 4. Model (`teacher_models.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| TM1 | 26-41 | P1 | `TeachingSchedule.fromJson()` — handle `jamData` dari `jam_pelajaran` (nested object), tapi **juga fallback ke `day`/`start_time`**. Ini karena nama tabel tidak konsisten | Setelah rename tabel, sederhanakan: `day: json['day'], startTime: json['start_time'], endTime: json['end_time']` |
| TM2 | 31-34 | P1 | **Key Indonesia**: `guru_id`, `mapel_id`, `kelas_id` — harusnya `teacher_id`, `subject_id`, `class_id` | Ganti setelah schema konsisten |
| TM3 | 35-37 | P2 | `day`, `startTime`, `endTime` fallback dari nested `jamData` — fragile, rentan NullPointerException jika `jam_pelajaran` null tapi `day` juga null | Sederhanakan setelah schema fix |

### 5. Jadwal Widget (`teacher_jadwal_widget.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| JW1 | 108 | P2 | Selected chip warna `Colors.blue.shade100` — tidak konsisten dengan tema hijau GM | Ganti ke `_primaryGreen.withOpacity(0.15)` |
| JW2 | 164 | P2 | Warna `Color(0xFF2B3674)` pada judul subject di card jadwal | Ganti ke `Color(0xFF1B5E20)` |
| JW3 | 154 | P2 | Icon container warna `Colors.blue.shade50` | Ganti ke hijau |
| JW4 | 48-70 | P2 | Load data: chain 3 async calls (profile → semester → schedule) — jika salah satu gagal, semua error | Tambah error handling per-step |

### 6. Absensi (`teacher_absensi_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| AB1 | 49-59 | **P0** | **Simulasi**: `_saveAttendance()` hanya `await Future.delayed(Duration(seconds: 1))` — **data absensi tidak pernah disimpan ke database** | Implementasi INSERT ke tabel `attendance` |
| AB2 | 42 | P1 | Default semua siswa `'hadir'` — riskan: guru lupa mengisi → semua dianggap hadir | Default kosong/null, dan validasi sebelum save: pastikan semua siswa sudah diisi |
| AB3 | - | P2 | Tidak ada field `date` — absensi untuk tanggal berapa? | Tambah `DateTime.now()` atau picker tanggal |
| AB4 | - | P2 | Tidak ada field `semester_id` atau `academic_year_id` — absensi lintas tahun jadi ambigu | Tambah filter semester |

**Implementasi save attendance yang benar:**

```dart
Future<void> _saveAttendance() async {
  await safeCall(
    context: context,
    successMessage: 'Absensi berhasil disimpan',
    action: () async {
      final now = DateTime.now();
      for (var entry in _attendance.entries) {
        final studentId = entry.key;
        final status = entry.value;
        final id = 'att_${now.millisecondsSinceEpoch}_$studentId';
        await _d1Service.query("""
          INSERT INTO attendance (id, student_id, subject_id, date, status, created_at)
          VALUES (?, ?, ?, ?, ?, ?)
        """, params: [
          id, studentId, widget.subjectId,
          now.toIso8601String().split('T')[0],
          status, now.toIso8601String()
        ]);
      }
      if (mounted) Navigator.pop(context);
    },
  );
}
```

### 7. Nilai (`teacher_nilai_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| NL1 | 52-58 | **P0** | **Simulasi**: `_saveScores()` hanya `await Future.delayed(Duration(seconds: 1))` — **data nilai tidak pernah disimpan ke database** | Implementasi INSERT/UPDATE ke tabel `student_grades` |
| NL2 | - | P2 | Tidak ada validasi range nilai (0-100) | Tambah validasi di TextField |
| NL3 | 44 | P1 | Default nilai semua siswa `0.0` — membingungkan (apakah belum diisi atau dapat 0?) | Default kosong, validasi semua terisi sebelum save |

**Implementasi save nilai yang benar:**

```dart
Future<void> _saveScores() async {
  await safeCall(
    context: context,
    successMessage: 'Nilai ${widget.jenisNilai} berhasil disimpan',
    action: () async {
      final now = DateTime.now();
      for (var entry in _scores.entries) {
        await _d1Service.query("""
          INSERT INTO student_grades (id, student_id, subject_id, score, grade_type, semester_id, created_at)
          VALUES (?, ?, ?, ?, ?, ?, ?)
          ON CONFLICT(student_id, subject_id, grade_type) 
          DO UPDATE SET score = ?, updated_at = ?
        """, params: [
          'grade_${now.millisecondsSinceEpoch}_${entry.key}',
          entry.key, widget.subjectId, entry.value,
          widget.jenisNilai, _activeSemesterId,
          now.toIso8601String(),
          entry.value, now.toIso8601String()
        ]);
      }
      if (mounted) Navigator.pop(context);
    },
  );
}
```

### 8. Materi (`teacher_materi_unified_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| MT1 | 93, 102 | P2 | Navigasi ke `BimbelMateriScreen` (file bimbel) — reuse boleh, tapi title tidak spesifik | Ganti title dinamis sesuai konteks |
| MT2 | 156-160 | **P0** | **Data arsip 100% dummy/hardcoded** — tidak diambil dari database | Implementasi query dari tabel materi |
| MT3 | 213-287 | P2 | "Bagikan ke Kelas" juga simulasi — hanya SnackBar sukses tanpa INSERT ke DB | Simpan ke tabel `class_materials` atau `teaching_materials` |
| MT4 | - | P2 | Tidak ada upload file langsung (hanya link YouTube/Drive) | Tambah upload file ke R2 Storage |

### 9. Exam Proctoring (`teacher_exam_proctoring_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| EP1 | 28 | **P0** | **Search by `supervisor_name` (string nama)** — bukan ID guru. Risiko: nama duplikat, nama berubah, salah orang | Ganti query pakai `teacher_id` atau `user_id` |
| EP2 | 28 | P1 | Query `SELECT * FROM exam_schedules WHERE supervisor_name = ?` — tabel `exam_schedules` tidak ada di schema D1 (harusnya `exam_schedules` di WK module) | Konsolidasi schema: pastikan tabel `exam_schedules` ada dengan field `teacher_id` |
| EP3 | 45 | P2 | AppBar warna `Colors.blue.shade800` — tidak konsisten dengan tema hijau GM | Ganti ke `Color(0xFF2E7D32)` |

### 10. Wali Kelas Rekap (`wali_kelas_rekap_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| WR1 | 61 | P2 | `backgroundColor: const Color(0xFF2B3674)` — indigo | Ganti ke hijau |
| WR2 | 141 | P2 | Tombol "Tambah Catatan" warna `Color(0xFF2B3674)` — indigo | Ganti ke hijau |
| WR3 | 95 | P2 | Key `mapel_nama` — campur Indonesia-Inggris | Konsisten: `subject_name` |
| WR4 | 112 | P2 | Key `siswa_nama` — campur Indonesia-Inggris | Konsisten: `student_name` |
| WR5 | 158, 160, 162 | P2 | Key `kategori`, `catatan`, `guru_nama` — campur Indonesia | Konsisten Inggris: `category`, `note`, `teacher_name` |
| WR6 | 85-100 | P1 | `_buildAkademikTab()` — menampilkan skor tanpa konteks (nilai untuk mapel apa, semester apa, jenis tugas apa) | Tambah informasi konteks |

### 11. Wali Kelas Data Siswa (`wali_kelas_data_siswa_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| WD1 | 70, 93 | P2 | `Color(0xFF2B3674)` — indigo pada foreground dan text | Ganti ke hijau |
| WD2 | - | P2 | Tidak ada kolom pencarian siswa (search) | Tambah search bar |
| WD3 | - | P2 | Tidak ada informasi tambahan (alamat, tempat/tgl lahir) | Tampilkan field lengkap siswa |

---

## Ringkasan Query Bermasalah

| File:Baris | Query (Salah) | Masalah |
|------------|---------------|---------|
| `teacher_service.dart:14` | `FROM jadwal_pelajaran` | Tabel tidak ada di schema (harus `teaching_schedules`) |
| `teacher_service.dart:14-17` | `ts.kelas_id`, `ts.mapel_id`, `ts.guru_id` | Kolom tidak konsisten (harus `class_id`, `subject_id`, `teacher_id`) |
| `teacher_service.dart:31` | `SELECT ... nama FROM teachers` | Field `nama` tidak ada (harus `name`) |
| `teacher_service.dart:43` | `WHERE ... status = 'active'` | Kolom `status` tidak ada (harus `is_active = 1`) |
| `wali_kelas_service.dart:32-35` | JOIN `student_parents` dan `parents` | Tabel mungkin tidak ada di schema |
| `wali_kelas_service.dart:51-56` | JOIN `student_grades` tanpa filter semester | Data semua semester tercampur |
| `teacher_exam_proctoring_screen.dart:28` | `supervisor_name = ?` | Search by string nama (fragile) |

---

## Isu Schema / Tabel

| ID | Tabel | Status |
|----|-------|--------|
| SC1 | `teaching_schedules` (schema) vs `jadwal_pelajaran` (query) | **MISMATCH** — query pakai `jadwal_pelajaran` |
| SC2 | `attendance` | Dipakai di query tapi perlu verifikasi ada di schema |
| SC3 | `student_grades` | Dipakai di query tapi perlu verifikasi |
| SC4 | `student_parents` + `parents` | Mungkin tidak ada di schema |
| SC5 | `development_notes` | Perlu verifikasi DDL + pastikan `id` auto-generate |
| SC6 | `exam_schedules` | Perlu verifikasi DDL + kolom `teacher_id` bukan `supervisor_name` |
| SC7 | `class_materials` / `teaching_materials` | Belum ada — untuk fitur materi arsip |

---

## Warna Tidak Konsisten (Indigo `#2B3674`)

| File | Baris | Elemen |
|------|-------|--------|
| `teacher_jadwal_widget.dart` | 164 | Judul subject di card jadwal |
| `wali_kelas_rekap_screen.dart` | 61 | AppBar background |
| `wali_kelas_rekap_screen.dart` | 141 | Tombol "Tambah Catatan" |
| `wali_kelas_data_siswa_screen.dart` | 70 | Foreground appBar |
| `wali_kelas_data_siswa_screen.dart` | 93 | Nama siswa di ExpansionTile |

---

## Prioritas Perbaikan

### P0 (Critical — data tidak tersimpan)
1. **AB1** — Absensi tidak pernah disimpan ke DB (simulasi `Future.delayed`)
2. **NL1** — Nilai tidak pernah disimpan ke DB (simulasi `Future.delayed`)
3. **MT2** — Arsip materi hardcoded/dummy
4. **EP1** — Exam proctoring search by string nama (fragile)
5. **TS4** — Query profil guru pakai field `nama` yang tidak ada

### P1 (High — logic & query error)
1. **TS2, TS3** — Query jadwal tanpa filter semester + tabel salah
2. **TS5** — Query students pakai `status` bukan `is_active`
3. **WK2-WK4** — Query join tabel yang mungkin tidak ada
4. **TD4-TD5** — Absensi/Nilai hardcoded ke `_schedules.first` tanpa pilih kelas
5. **AB2** — Default 'hadir' untuk semua siswa

### P2 (Medium — UI/UX & best practice)
1. **WR1, WR2, WD1, JW2** — Warna indigo (`#2B3674`) di 5 lokasi
2. **TS1** — Duplicate import
3. **TD6** — Dead code `_buildInfoLabel`
4. **TM1-TM3** — Model key campur aduk
5. Semua issue UI/UX lainnya
