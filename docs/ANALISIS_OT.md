# ANALISIS MODUL ORANG TUA (OT)
**Sistem Informasi Madrasah** — Audit per-baris untuk 11 file modul Orang Tua
**Tanggal**: Juli 2026

---

## RINGKASAN

| Metrik | Nilai |
|---|---|
| Total file | 11 (1 dashboard, 1 submenus, 1 service, 1 models, 1 widget, 6 presentation screens) |
| Total baris | ~2,350 |
| Temuan P0 (Critical) | 5 |
| Temuan P1 (High) | 8 |
| Temuan P2 (Medium/Low) | 12 |
| Total temuan | 25 |

---

## P0 — CRITICAL

### OT-P0-01: Query tabel `absensi` — tidak ada di skema kanonik (`parent_service.dart:39`)
- File: `lib/features/parent/services/parent_service.dart:39`
- Query: `SELECT * FROM absensi WHERE siswa_id = ? AND tanggal = ?`
- Skema kanonik (`schema_lengkap_d1.sql`): tabel bernama `attendance`, kolom `student_id`, `date`
- Dampak: Query akan return empty set atau error di D1 karena tabel tidak eksis dengan nama/schema tersebut.
- Fix: Ganti ke `attendance`, kolom `student_id` dan `date`.

### OT-P0-02: Query tabel `nilai_siswa` — tidak ada di skema kanonik (`parent_service.dart:98`)
- File: `lib/features/parent/services/parent_service.dart:98`
- Query: `SELECT sg.*, sub.nama as mapel_nama FROM nilai_siswa sg JOIN subjects sub ON sg.mapel_id = sub.id`
- Skema kanonik: tabel `student_grades`, kolom `student_id`, `subject_id`, `score`, `type`
- Dampak: Sama seperti P0-01 — tabel tidak eksis.
- Fix: Ganti ke `student_grades`, sesuaikan nama kolom.

### OT-P0-03: Query tabel `jadwal_pelajaran` dengan kolom lawas (`parent_service.dart:111, 183`)
- File: `lib/features/parent/services/parent_service.dart:111` dan `:183`
- Query: `FROM jadwal_pelajaran ts JOIN students stu ON ts.kelas_id = stu.kelas_id JOIN subjects sub ON ts.mapel_id = sub.id JOIN teachers t ON ts.guru_id = t.id`
- Skema kanonik: tabel `teaching_schedules`, kolom `class_id`, `subject_id`, `teacher_id`
- Kolom `kelas_id`, `mapel_id`, `guru_id` tidak dikenal di `teaching_schedules`.
- Dampak: Query gagal total — error SQL di D1.
- Fix: Ganti semua referensi ke `teaching_schedules` dan kolom kanonik.

### OT-P0-04: Query tabel `pembayaran_spp`, `biaya_lainnya`, `tabungan` — tidak ada di skema kanonik (`parent_service.dart:56, 67, 77, 85`)
- File: `lib/features/parent/services/parent_service.dart`
- Tabel `pembayaran_spp`, `biaya_lainnya`, `tabungan` tidak ada di `schema_lengkap_d1.sql`
- Tabel-tabel ini hanya dibuat via runtime ALTER TABLE di modul AK (lihat ANALISIS_AK.md)
- Dampak: Jika AK module runtime belum dijalankan, tabel tidak eksis → query gagal.
- Fix: Definisikan ketiga tabel di schema kanonik, atau gunakan tabel keuangan terpadu.

### OT-P0-05: Profile photo upload violating read-only contract (`parent_dashboard_screen.dart:474-503`)
- File: `lib/features/parent/parent_dashboard_screen.dart:491`
- Kode: `await d1.query("UPDATE users SET profile_url = ? WHERE id = ?", params: [previewLink, userId]);`
- Dokumen SINKRONISASI DATA & ROLE.md (pasal 5.5): OT memiliki **WRITE AUTHORITY = NONE** — "❌ NONE"
- Namun dashboard OT melakukan **UPDATE users** langsung ke database.
- Dampak: Pelanggaran arsitektur read-only. Orang tua bisa memodifikasi data user.
- Fix: Hapus kemampuan write. Gunakan endpoint terbatas atau hapus fitur upload profile untuk OT.

---

## P1 — HIGH

### OT-P1-01: Parent-child linking tanpa tabel relasi kanonik (`parent_service.dart:12-22`)
- File: `lib/features/parent/services/parent_service.dart:12-22`
- Query profil: `LEFT JOIN students s ON (u.id = s.user_id OR u.nis_nip = s.nis)`
- Tidak ada tabel `parent_students` atau kolom `parent_id` di `students` dalam skema kanonik.
- Mengandalkan `nis_nip = nis` sebagai fallback — sangat rapuh (false positive).
- Dampak: Linking tidak reliable. Orang tua bisa melihat data anak yang salah.
- Fix: Buat tabel `parent_students` kanonik: `(id, parent_user_id, student_id, relationship)`.

### OT-P1-02: Nested access ke `program_bimbel.guru.nama` — tidak sesuai struktur data (`parent_submenus_screen.dart:127-128`)
- File: `lib/features/parent/parent_submenus_screen.dart:127-128`
- Kode: `final prog = _programs[index]['program_bimbel']; final tutor = prog['guru']?['nama'] ?? 'Tutor Eksternal';`
- `getStudentBimbelPrograms()` mengembalikan flat `List<Map<String, dynamic>>` dengan key `program_name`, `teacher_name`
- Tidak ada key `program_bimbel` atau `guru` → nested access akan null.
- Dampak: Tutor selalu tampil sebagai 'Tutor Eksternal' meskipun data ada.
- Fix: Ubah akses ke `_programs[index]['program_name']` dan `_programs[index]['teacher_name']`.

### OT-P1-03: Missing "Lihat Rapor per Semester" — gap fungsional
- STRUKTUR ROLE & MENU TERKONSOLIDASI.md (poin 9.1): OT harus bisa "Lihat Rapor per Semester"
- Tidak ada satu pun screen di modul OT yang menampilkan rapor.
- `ParentAkademikRaporScreen` di `parent_submenus_screen.dart:147-151` adalah placeholder: `Center(child: Text('Data rapor sedang diproses.'))`
- Dampak: Fitur rapor tidak tersedia untuk orang tua.
- Fix: Implementasi screen rapor dengan data dari `student_grades` → rapor WK validation flow.

### OT-P1-04: Theme color inconsistency across OT screens
- Dashboard: green theme (`Color(0xFF2E7D32)`, `Color(0xFF4CAF50)`)
- `parent_akademik_screen.dart`: `Colors.blue` (TabBar), `Colors.deepOrange.shade700` (sub-screen appbar)
- `parent_bimbel_screen.dart`: `Colors.teal.shade700`
- `parent_exam_schedule_screen.dart`: `Colors.orange.shade700`
- `parent_jadwal_widget.dart`: `Colors.deepOrange`
- `parent_materi_screen.dart`: `Colors.purple.shade700`
- `parent_tabungan_screen.dart`: `Colors.blue`
- Tidak ada satu warna tematik per role. 7 warna berbeda untuk 8 screen.
- Fix: Tetapkan 1 warna tematik untuk OT (misal: deepPurple atau teal) dan gunakan konsisten.

### OT-P1-05: Direct D1Service usage bypassing service layer
- `parent_keuangan_screen.dart:186-196`: `_loadFiscalInfo()` langsung menggunakan `D1Service()` tanpa melalui `ParentService`
- `parent_exam_schedule_screen.dart:15, 28-31`: langsung `D1Service()` tanpa service layer
- Melanggar pola arsitektur layer (Screen → Service → D1Service).
- Dampak: Sulit di-test, duplikasi logic query.
- Fix: Pindahkan query ke `ParentService`.

### OT-P1-06: Akses kolom tidak dikenal di `nilai_siswa`/`student_grades` (`parent_submenus_screen.dart:54-56`)
- File: `lib/features/parent/parent_submenus_screen.dart:54-56`
- Kode: `final mapel = grade['mapel']?['nama'] ?? 'Mata Pelajaran'; final score = grade['skor'].toString(); final category = grade['kategori'] ?? 'Tugas';`
- Kolom `mapel` (nested), `skor`, `kategori` tidak ada di query hasil `getStudentGrades()` yang return `mapel_nama` dan tanpa `skor`/`kategori`.
- Dampak: Nilai tidak tampil, hanya placeholder.
- Fix: Akses `grade['mapel_nama']`, `grade['score']`, `grade['type']`.

### OT-P1-07: Absensi history placeholder (`parent_akademik_screen.dart:117-127`)
- File: `lib/features/parent/parent_akademik_screen.dart:117`
- Tampilan: `Center(child: Text('Fitur riwayat absensi sedang disinkronkan.'))`
- Gap dari menu requirement: OT harus bisa lihat "Absensi per Semester"
- Fix: Implementasi dengan query ke `attendance` table.

### OT-P1-08: Duplicate imports
- `parent_service.dart:2,4`: `import 'package:flutter/foundation.dart'` dua kali
- `parent_bimbel_screen.dart:2,4,6`: `import 'package:flutter/foundation.dart'` tiga kali
- Tidak menyebabkan error runtime, tetapi code smell dan menambah ukuran bundle.

---

## P2 — MEDIUM / LOW

### OT-P2-01: `getStudentBimbelPrograms` hanyalah alias (`parent_service.dart:271-272`)
- Baris: `Future<List<Map<String, dynamic>>> getStudentBimbelPrograms(String studentId) => getStudentBimbelDetail(studentId);`
- Tidak ada nilai tambah. Buang alias dan panggil langsung `getStudentBimbelDetail`.

### OT-P2-02: Temporary fetch wrapper yang tidak diperlukan (`parent_tabungan_screen.dart:47-49`)
- File: `lib/features/parent/presentation/parent_tabungan_screen.dart:47-49`
- Kode: `Future<List<Map<String, dynamic>>> _fetchHistoryFromD1(String studentId) async { final results = await _service.getStudentSavingsHistory(studentId); return results; }`
- Komentar: "Helper fetch sementara sebelum ParentService diupdate permanen"
- Method `getStudentSavingsHistory` sudah ada di service. Wrapper tidak berguna.
- Fix: Panggil `_service.getStudentSavingsHistory` langsung.

### OT-P2-03: Class level extraction rapuh (`parent_dashboard_screen.dart:299-303`)
- File: `lib/features/parent/parent_dashboard_screen.dart:299-303`
- Kode: `if (_profile!.childClass.contains('XII')) { classLevel = 'XII'; } else if (_profile!.childClass.contains('XI')) { classLevel = 'XI'; }`
- Tidak handle kelas X secara eksplisit (default 'X') — OK untuk sekarang, tapi rapuh jika format kelas berubah.
- Juga tidak handle suffix A/B/C dll.
- Fix: Pakai regex atau mapping dari field `class_level` di tabel `classes`.

### OT-P2-04: Tidak ada error handling untuk null safety di beberapa tempat
- `parent_akademik_screen.dart:34-43`: catch block tidak handle error, hanya `setState(() => _isLoading = false)`
- `parent_keuangan_screen.dart:38-40`: sama
- `parent_bimbel_screen.dart:53-55`: sama
- Setidaknya tampilkan snackbar error ke user.

### OT-P2-05: Tidak ada pagination untuk list data
- Semua screen load data tanpa batas. `_grades`, `_history`, `_materi`, `_tugas`, `_payments`, `_sessions`, `_progress`, `_meetings`, `_questions` — semua full fetch.
- Untuk siswa dengan banyak data, bisa slow/lag. Tambahkan pagination atau limit query.

### OT-P2-06: `_buildInfoLabel` method tidak pernah dipakai (`parent_dashboard_screen.dart:603-616`)
- Method `_buildInfoLabel` didefinisikan di dashboard (line 603) tapi tidak pernah dipanggil.
- Dead code. Hapus.

### OT-P2-07: `_showComingSoon` tidak pernah dipanggil (`parent_dashboard_screen.dart:618-629`)
- Method `_showComingSoon` tidak dipanggil di dashboard.
- Dead code. Hapus atau gunakan untuk placeholder menu yang belum ada screen.

### OT-P2-08: Tidak ada loading indicator untuk profile image upload (`parent_dashboard_screen.dart:474-503`)
- `_isLoading` di-set true/false tapi tidak ada indikator visual di tombol atau avatar.
- User tidak tahu sedang upload. Tambahkan CircularProgressIndicator overlay.

### OT-P2-09: `_scheduleService` dan `_academicService` dipakai tanpa Provider (`parent_jadwal_widget.dart:17-18`)
- File: `lib/features/parent/presentation/parent_jadwal_widget.dart:17-18`
- Instance langsung: `ScheduleService()` dan `AcademicService()`
- Tidak menggunakan Riverpod provider. Konsistensi: gunakan provider atau ref.

### OT-P2-10: `ParentAkademikRaporScreen` dan `ParentAkademikAbsensiScreen` didefinisikan di file submenus (`parent_submenus_screen.dart:147-157`)
- Dua screen berada di file yang sama dengan menu definitions.
- Violasi single-responsibility. Pisahkan ke file sendiri di `presentation/`.

### OT-P2-11: Nama file `parent_submenus_screen.dart` tidak deskriptif
- File ini berisi definisi screen (Nilai, BimbelProgram, Rapor, Absensi) bukan hanya submenus.
- Rename ke `parent_sub_screens.dart` atau pecah per screen.

### OT-P2-12: Tidak ada unit test atau widget test
- Tidak ada file test untuk modul OT.
- Tidak ada `test/parent/` directory.
- Karena query ke D1, minimal integration test perlu ditambahkan.

---

## SUMMARY BY SEVERITY

| Severity | Count | Key Issues |
|---|---|---|
| **P0** | 5 | Wrong table names (`absensi`, `nilai_siswa`, `jadwal_pelajaran`, `pembayaran_spp`/`biaya_lainnya`/`tabungan`), read-only violation (UPDATE users) |
| **P1** | 8 | No parent_students linking, nested access bug, missing rapor, theme inconsistency, direct D1 bypass, wrong column access, absensi placeholder, duplicate imports |
| **P2** | 12 | Useless alias, temporary wrapper, fragile class extraction, no error handling, no pagination, dead code, missing upload indicator, non-provider services, misplaced screen classes, bad naming, no tests |
| **Total** | **25** | |

---

## AFFECTED FILES

| File | P0 | P1 | P2 | Total |
|---|---|---|---|---|
| `services/parent_service.dart` | 4 | 2 | 1 | 7 |
| `parent_dashboard_screen.dart` | 1 | 0 | 4 | 5 |
| `parent_submenus_screen.dart` | 0 | 2 | 2 | 4 |
| `presentation/parent_akademik_screen.dart` | 0 | 1 | 1 | 2 |
| `presentation/parent_bimbel_screen.dart` | 0 | 1 | 1 | 2 |
| `presentation/parent_exam_schedule_screen.dart` | 0 | 1 | 0 | 1 |
| `presentation/parent_keuangan_screen.dart` | 0 | 1 | 0 | 1 |
| `presentation/parent_jadwal_widget.dart` | 0 | 0 | 1 | 1 |
| `presentation/parent_materi_screen.dart` | 0 | 0 | 0 | 0 |
| `presentation/parent_tabungan_screen.dart` | 0 | 0 | 1 | 1 |
| `models/parent_models.dart` | 0 | 0 | 0 | 0 |

---

## SCHEMA CROSS-REFERENCE

| Query Table in Code | Canonical Table | Match? |
|---|---|---|
| `absensi` | `attendance` | ❌ |
| `pembayaran_spp` | not in schema | ❌ |
| `biaya_lainnya` | not in schema | ❌ |
| `tabungan` | not in schema | ❌ |
| `nilai_siswa` | `student_grades` | ❌ |
| `jadwal_pelajaran` | `teaching_schedules` | ❌ |
| `announcements` | `announcements` | ✅ |
| `bimbel_programs` | `bimbel_programs` | ✅ |
| `bimbel_participants` | `bimbel_participants` | ✅ |
| `bimbel_sessions` | `bimbel_sessions` | ✅ |
| `bimbel_progress` | `bimbel_progress` | ✅ |
| `bimbel_materi` | `bimbel_materi` | ✅ |
| `exam_schedules` | `exam_schedules` | ✅ |
| `users` | `users` | ✅ |
| `students` | `students` | ✅ |
| `classes` | `classes` | ✅ |
| `teachers` | `teachers` | ✅ |
| `subjects` | `subjects` | ✅ |
| `time_slots` | `time_slots` | ✅ |
| `system_settings` | `system_settings` | ✅ |
