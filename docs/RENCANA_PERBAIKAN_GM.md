# Rencana Perbaikan Modul Guru Mapel (GM)

## Ringkasan

Modul GM mencakup **11 file** (Dashboard, Jadwal, Absensi, Nilai, Materi, Exam Proctoring, Service + Wali Kelas: Rekap, Data Siswa, Service).

**Temuan kritis:** Absensi dan Nilai **tidak pernah menyimpan data ke database** (hanya simulasi `Future.delayed`). Query pakai tabel/kolom yang tidak sesuai schema. 7 query bermasalah. 5 warna indigo tidak konsisten.

Dokumen ini merinci **~23 item perbaikan** dalam 4 fase.

---

## Fase 0 — Perbaikan Darurat (P0, 3 hari)

### 0.1 Fix Absensi — Simpan ke Database

**File:** `teacher_absensi_screen.dart:49-59`

**Masalah:** Method `_saveAttendance()` hanya simulasi — data tidak pernah tersimpan.

**Perbaikan:**

```dart
Future<void> _saveAttendance() async {
  await safeCall(
    context: context,
    successMessage: 'Absensi berhasil disimpan',
    action: () async {
      final d1 = D1Service();
      final now = DateTime.now();
      final dateStr = now.toIso8601String().split('T')[0];
      final timestamp = now.toIso8601String();

      for (var entry in _attendance.entries) {
        final studentId = entry.key;
        final status = entry.value;
        final id = 'att_${now.millisecondsSinceEpoch}_$studentId';

        // Cek apakah sudah ada absensi untuk student + subject + date ini
        final existing = await d1.query(
          "SELECT id FROM attendance WHERE student_id = ? AND subject_id = ? AND date = ?",
          params: [studentId, widget.subjectId, dateStr]
        );

        if (existing.isNotEmpty) {
          // UPDATE
          await d1.query(
            "UPDATE attendance SET status = ?, updated_at = ? WHERE id = ?",
            params: [status, timestamp, existing.first['id']]
          );
        } else {
          // INSERT
          await d1.query("""
            INSERT INTO attendance (id, student_id, subject_id, date, status, created_at)
            VALUES (?, ?, ?, ?, ?, ?)
          """, params: [id, studentId, widget.subjectId, dateStr, status, timestamp]);
        }
      }
      if (mounted) Navigator.pop(context);
    },
  );
}
```

**Tambah DDL jika tabel `attendance` belum ada:**

```sql
CREATE TABLE IF NOT EXISTS attendance (
    id TEXT PRIMARY KEY,
    student_id TEXT NOT NULL,
    subject_id TEXT NOT NULL,
    date TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('hadir', 'sakit', 'izin', 'alfa')),
    notes TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME,
    FOREIGN KEY (student_id) REFERENCES students(id),
    FOREIGN KEY (subject_id) REFERENCES subjects(id)
);
CREATE INDEX IF NOT EXISTS idx_attendance_student_subject ON attendance(student_id, subject_id, date);
```

### 0.2 Fix Nilai — Simpan ke Database

**File:** `teacher_nilai_screen.dart:51-59`

**Masalah:** Method `_saveScores()` hanya simulasi — data tidak pernah tersimpan.

**Perbaikan:**

```dart
Future<void> _saveScores() async {
  await safeCall(
    context: context,
    successMessage: 'Nilai ${widget.jenisNilai} berhasil disimpan',
    action: () async {
      final d1 = D1Service();
      final now = DateTime.now();
      final timestamp = now.toIso8601String();

      // Dapatkan active semester
      final semesterResult = await d1.query(
        "SELECT id FROM semesters WHERE is_active = 1 LIMIT 1"
      );
      final semesterId = semesterResult.isNotEmpty ? semesterResult.first['id']?.toString() : null;

      for (var entry in _scores.entries) {
        final studentId = entry.key;
        final score = entry.value;

        // Upsert: INSERT ON CONFLICT UPDATE
        final existing = await d1.query(
          "SELECT id FROM student_grades WHERE student_id = ? AND subject_id = ? AND grade_type = ? AND semester_id = ?",
          params: [studentId, widget.subjectId, widget.jenisNilai, semesterId]
        );

        if (existing.isNotEmpty) {
          await d1.query(
            "UPDATE student_grades SET score = ?, updated_at = ? WHERE id = ?",
            params: [score, timestamp, existing.first['id']]
          );
        } else {
          final id = 'grade_${now.millisecondsSinceEpoch}_$studentId';
          await d1.query("""
            INSERT INTO student_grades (id, student_id, subject_id, score, grade_type, semester_id, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
          """, params: [id, studentId, widget.subjectId, score, widget.jenisNilai, semesterId, timestamp]);
        }
      }
      if (mounted) Navigator.pop(context);
    },
  );
}
```

**Tambah field `semester_id` di `student_grades` jika belum ada:**

```sql
ALTER TABLE student_grades ADD COLUMN semester_id TEXT;
ALTER TABLE student_grades ADD COLUMN grade_type TEXT DEFAULT 'Tugas';
ALTER TABLE student_grades ADD COLUMN updated_at DATETIME;
CREATE INDEX IF NOT EXISTS idx_grades_lookup ON student_grades(student_id, subject_id, grade_type, semester_id);
```

### 0.3 Fix Exam Proctoring — Search by ID, Bukan Nama

**File:** `teacher_exam_proctoring_screen.dart:23-37`

```dart
// SEBELUM (RUSAK):
final results = await _d1Service.query(
  "SELECT * FROM exam_schedules WHERE supervisor_name = ? ORDER BY date_label ASC, session_name ASC",
  params: [widget.teacherName],
);

// SESUDAH (BENAR):
final results = await _d1Service.query("""
  SELECT es.* 
  FROM exam_schedules es 
  WHERE es.teacher_id = ? 
  ORDER BY es.date_label ASC, es.session_name ASC
""", params: [widget.teacherId]); // ← perlu teacherId, bukan teacherName
```

**Update class constructor:**

```dart
class TeacherExamProctoringScreen extends StatefulWidget {
  final String teacherId;    // ← tambah field ID
  final String teacherName;  // ← tetap ada untuk display

  const TeacherExamProctoringScreen({
    super.key,
    required this.teacherId,    // ← required
    required this.teacherName,  // ← required
  });
}
```

**Update caller di dashboard (`teacher_dashboard_screen.dart:373-376`):**

```dart
Navigator.push(context, MaterialPageRoute(builder: (_) => TeacherExamProctoringScreen(
  teacherId: _profile!['id'],        // ← kirim ID
  teacherName: _profile!['nama'],
)));
```

### 0.4 Fix Query Profil Guru — Field `nama` → `name`

**File:** `teacher_service.dart:31`

```dart
// SEBELUM:
final sql = "SELECT id, nip, nama, is_wali_kelas FROM teachers WHERE user_id = ? LIMIT 1";

// SESUDAH:
final sql = "SELECT id, nip, name as nama, is_wali_kelas FROM teachers WHERE user_id = ? LIMIT 1";
```

### 0.5 Fix Arsip Materi — Ambil dari DB, Bukan Hardcoded

**File:** `teacher_materi_unified_screen.dart:154-211`

```dart
// 1. Hapus dummyArsip
// 2. Ganti dengan state + fetch dari DB

List<Map<String, dynamic>> _materiArsip = [];

Future<void> _loadArsip() async {
  final d1 = D1Service();
  final results = await d1.query("""
    SELECT tm.*, c.name as class_name, s.name as subject_name
    FROM teaching_materials tm
    JOIN classes c ON tm.class_id = c.id
    JOIN subjects s ON tm.subject_id = s.id
    WHERE tm.teacher_id = ?
    ORDER BY tm.created_at DESC
  """, params: [widget.profile['id']]);
  setState(() => _materiArsip = List<Map<String, dynamic>>.from(results));
}
```

**Tambah DDL untuk `teaching_materials`:**

```sql
CREATE TABLE IF NOT EXISTS teaching_materials (
    id TEXT PRIMARY KEY,
    teacher_id TEXT NOT NULL,
    class_id TEXT NOT NULL,
    subject_id TEXT NOT NULL,
    title TEXT NOT NULL,
    type TEXT NOT NULL,          -- 'video', 'document', 'link'
    url TEXT,
    description TEXT,
    is_archived INTEGER DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (teacher_id) REFERENCES teachers(id),
    FOREIGN KEY (class_id) REFERENCES classes(id),
    FOREIGN KEY (subject_id) REFERENCES subjects(id)
);
```

### 0.6 Fix Warna Indigo → Hijau (5 lokasi)

| File | Baris | Ganti |
|------|-------|-------|
| `teacher_jadwal_widget.dart` | 164 | `Color(0xFF2B3674)` → `Color(0xFF1B5E20)` |
| `wali_kelas_rekap_screen.dart` | 61 | `Color(0xFF2B3674)` → `Color(0xFF1B5E20)` |
| `wali_kelas_rekap_screen.dart` | 141 | `Color(0xFF2B3674)` → `Color(0xFF2E7D32)` |
| `wali_kelas_data_siswa_screen.dart` | 70 | `Color(0xFF2B3674)` → `Color(0xFF1B5E20)` |
| `wali_kelas_data_siswa_screen.dart` | 93 | `Color(0xFF2B3674)` → `Color(0xFF1B5E20)` |

---

## Fase 1 — Schema & Query Fix (P1, 3 hari)

### 1.1 Standardisasi Nama Tabel

| Query (Salah) | File:Baris | Ganti ke |
|---------------|------------|----------|
| `FROM jadwal_pelajaran` | `teacher_service.dart:14` | `FROM teaching_schedules` |
| `ts.guru_id` | `teacher_service.dart:18` | `ts.teacher_id` |
| `ts.kelas_id` | `teacher_service.dart:15` | `ts.class_id` |
| `ts.mapel_id` | `teacher_service.dart:16` | `ts.subject_id` |
| `WHERE status = 'active'` | `teacher_service.dart:43` | `WHERE is_active = 1` |

### 1.2 Tambah Filter Semester di Query Jadwal

**File:** `teacher_service.dart:12-19`

```dart
final sql = """
  SELECT ts.*, c.name as class_name, s.name as subject_name, 
         t.start_time, t.end_time, t.day
  FROM teaching_schedules ts
  JOIN classes c ON ts.class_id = c.id
  JOIN subjects s ON ts.subject_id = s.id
  JOIN time_slots t ON ts.time_slot_id = t.id
  WHERE ts.teacher_id = ?
  AND ts.semester_id = ?
  AND ts.is_active = 1
""";
final results = await _d1Service.query(sql, params: [teacherId, activeSemesterId]);
```

### 1.3 Fix Model `TeachingSchedule.fromJson()`

**File:** `teacher_models.dart:26-41`

```dart
factory TeachingSchedule.fromJson(Map<String, dynamic> json) {
  return TeachingSchedule(
    id: json['id']?.toString() ?? '',
    teacherId: json['teacher_id']?.toString() ?? '',
    subjectId: json['subject_id']?.toString() ?? '',
    classId: json['class_id']?.toString() ?? '',
    day: json['day'] ?? '',
    startTime: json['start_time'] ?? '',
    endTime: json['end_time'] ?? '',
    className: json['class_name'],
    subjectName: json['subject_name'],
  );
}
```

### 1.4 Fix Wali Kelas Queries

**File:** `wali_kelas_service.dart`

```dart
// fetchStudentsWithParents — verifikasi tabel student_parents & parents
// Jika tidak ada, gunakan JOIN ke users:
Future<List<Map<String, dynamic>>> fetchStudentsWithParents(String classId) async {
  final sql = """
    SELECT s.*, u.full_name as parent_name, u.username as parent_phone
    FROM students s
    LEFT JOIN users u ON s.parent_user_id = u.id
    WHERE s.class_id = ? AND s.is_active = 1
    ORDER BY s.name
  """;
  ...
}

// fetchClassGradesRecap — tambah filter semester
Future<List<Map<String, dynamic>>> fetchClassGradesRecap(String classId, String semesterId) async {
  final sql = """
    SELECT sg.score, s.name as subject_name
    FROM student_grades sg
    JOIN subjects s ON sg.subject_id = s.id
    JOIN students st ON sg.student_id = st.id
    WHERE st.class_id = ? AND sg.semester_id = ?
  """;
  ...
}

// fetchClassAttendanceRecap — tambah filter periode
Future<List<Map<String, dynamic>>> fetchClassAttendanceRecap(String classId, String semesterId) async {
  final sql = """
    SELECT a.status, st.name as student_name
    FROM attendance a
    JOIN students st ON a.student_id = st.id
    WHERE st.class_id = ?
  """;
  ...
}

// addClassNote — generate ID
Future<void> addClassNote(String classId, String teacherId, String category, String note) async {
  final id = 'note_${DateTime.now().millisecondsSinceEpoch}';
  await _d1Service.query("""
    INSERT INTO development_notes (id, class_id, teacher_id, category, note, created_at)
    VALUES (?, ?, ?, ?, ?, ?)
  """, params: [id, classId, teacherId, category, note, DateTime.now().toIso8601String()]);
}
```

### 1.5 Fix Duplicate Import

**File:** `teacher_service.dart:2,4`

```dart
// Hapus baris 4: import 'package:flutter/foundation.dart'; (duplikat)
```

---

## Fase 2 — Logic & UX (P1-P2, 2 sprint)

### 2.1 Dashboard — Pilih Kelas untuk Absensi/Nilai

**File:** `teacher_dashboard_screen.dart`

**Masalah:** `_showSubmenuAbsensi()` dan `_showSubmenuNilai()` selalu pakai `_schedules.first.classId` — guru dengan >1 kelas tidak bisa memilih.

**Perbaikan — tambah dialog pemilihan jadwal:**

```dart
Future<TeachingSchedule?> _pilihJadwal() async {
  if (_schedules.isEmpty) {
    _showToast('Anda belum memiliki jadwal mengajar');
    return null;
  }
  if (_schedules.length == 1) return _schedules.first;

  // Tampilkan bottom sheet pilih jadwal
  return showModalBottomSheet<TeachingSchedule>(
    context: context,
    builder: (context) {
      return ListView(
        children: _schedules.map((s) => ListTile(
          title: Text('${s.subjectName} - ${s.className}'),
          subtitle: Text('${s.day} ${s.startTime}-${s.endTime}'),
          onTap: () => Navigator.pop(context, s),
        )).toList(),
      );
    },
  );
}
```

### 2.2 Absensi — Hapus Default 'Hadir'

**File:** `teacher_absensi_screen.dart:42`

```dart
// SEBELUM: _attendance[s['id']] = 'hadir'; // default hadir
// SESUDAH: biarkan null — validasi semua terisi sebelum save
```

**Tambah validasi:**

```dart
Future<void> _saveAttendance() async {
  // Validasi: semua siswa harus diisi
  final belumDiisi = _students.where((s) => _attendance[s['id']] == null).toList();
  if (belumDiisi.isNotEmpty) {
    context.showErrorSnackBar('${belumDiisi.length} siswa belum diisi absensinya');
    return;
  }
  // ... lanjut save
}
```

### 2.3 Dashboard — Filter Jadwal Hari Ini

**File:** `teacher_dashboard_screen.dart:269-275`

```dart
// Dapatkan nama hari hari ini (Indonesia)
final hariIni = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'][DateTime.now().weekday];
final jadwalHariIni = _schedules.where((s) => s.day == hariIni).toList();

// Tampilkan:
Text('${jadwalHariIni.length} Jadwal')
```

### 2.4 Wali Kelas Rekap — Standardisasi Key JSON

**File:** `wali_kelas_rekap_screen.dart`

| Key (Salah) | Baris | Ganti ke |
|-------------|-------|----------|
| `mapel_nama` | 95 | `subject_name` |
| `siswa_nama` | 112 | `student_name` |
| `kategori` | 158 | `category` |
| `catatan` | 160 | `note` |
| `guru_nama` | 162 | `teacher_name` |

### 2.5 Nilai — Validasi Range 0-100

**File:** `teacher_nilai_screen.dart`

```dart
onChanged: (val) {
  final score = double.tryParse(val) ?? 0.0;
  if (score < 0 || score > 100) {
    context.showErrorSnackBar('Nilai harus antara 0-100');
    return;
  }
  _scores[student['id']] = score;
},
```

---

## Fase 3 — UI/UX & Fitur Tambahan (P2, 2 sprint)

### 3.1 Dashboard
| Item | Detail |
|------|--------|
| **Jadwal hari ini** | Filter real-time by day name |
| **Pilih kelas** | Dialog pilih kelas sebelum absensi/nilai |
| **Dead code** | Hapus `_buildInfoLabel` (baris 765-777) |

### 3.2 Absensi
| Item | Detail |
|------|--------|
| **Tanggal otomatis** | Gunakan `DateTime.now()` |
| **Riwayat absensi** | Tampilkan history absensi per siswa per mapel |
| **Edit absensi** | Bisa ubah status yang sudah disimpan |

### 3.3 Nilai
| Item | Detail |
|------|--------|
| **Range 0-100** | Validasi input |
| **Grade type** | Dropdown: Tugas, PTS, PAS, Praktik |
| **Rata-rata kelas** | Tampilkan statistik setelah save |

### 3.4 Exam Proctoring
| Item | Detail |
|------|--------|
| **Search by ID** | Pakai `teacher_id` (Fase 0.3) |
| **Warna hijau** | AppBar hijau konsisten |

### 3.5 Wali Kelas
| Item | Detail |
|------|--------|
| **Search siswa** | Tambah search bar di Data Siswa |
| **Filter rekap** | Filter nilai by semester |
| **Warna konsisten** | Hijau untuk semua elemen |

### 3.6 Standardisasi Provider
| Item | Detail |
|------|--------|
| **Riverpod provider** | Buat `teacherServiceProvider`, `waliKelasServiceProvider` |
| **Jangan new Service()** di screen | Inject via Riverpod |

---

## Ringkasan Timeline

```
Fase 0 (P0 — Darurat) ─────────────── 3 hari
  │  0.1 Fix absensi → INSERT ke DB
  │  0.2 Fix nilai → INSERT ke DB
  │  0.3 Fix exam proctoring (ID vs nama)
  │  0.4 Fix query profil guru (nama → name)
  │  0.5 Fix arsip materi (hardcoded → DB)
  │  0.6 Fix warna indigo (5 lokasi)
  │
Fase 1 (P1 — Schema & Query) ───────── 3 hari
  │  1.1 Standardisasi nama tabel
  │  1.2 Filter semester di query
  │  1.3 Fix model TeachingSchedule
  │  1.4 Fix wali kelas queries
  │  1.5 Hapus duplicate import
  │
Fase 2 (P1-P2 — Logic & UX) ────────── 2 sprint (4 hari)
  │  2.1 Pilih kelas untuk absensi/nilai
  │  2.2 Hapus default 'hadir' + validasi
  │  2.3 Filter jadwal hari ini
  │  2.4 Standardisasi key JSON rekap
  │  2.5 Validasi range nilai 0-100
  │
Fase 3 (P2 — UI/UX & Fitur) ────────── 2 sprint (4 hari)
  │  Dashboard, Absensi, Nilai, Exam, Wali Kelas, Provider
```

**Total:** ~14 hari efektif (3 minggu)

---

## Daftar File yang Diubah

| Aksi | File | Fase |
|------|------|------|
| Edit | `teacher_dashboard_screen.dart` | 0, 2, 3 |
| Edit | `teacher_jadwal_widget.dart` | 0, 3 |
| Edit | `teacher_absensi_screen.dart` | 0, 2, 3 |
| Edit | `teacher_nilai_screen.dart` | 0, 2, 3 |
| Edit | `teacher_materi_unified_screen.dart` | 0, 3 |
| Edit | `teacher_exam_proctoring_screen.dart` | 0, 3 |
| Edit | `wali_kelas_rekap_screen.dart` | 0, 2, 3 |
| Edit | `wali_kelas_data_siswa_screen.dart` | 0, 3 |
| Edit | `services/teacher_service.dart` | 0, 1 |
| Edit | `services/wali_kelas_service.dart` | 0, 1, 2 |
| Edit | `models/teacher_models.dart` | 1 |
| Edit | `schema_lengkap_d1.sql` | 0, 1 |

**Total:** 11 file edit + 1 schema = **12 file affected**

---

## Catatan: File Bimbel (GB)

File `bimbel_*` di `lib/features/teacher/` adalah milik role **GB (Guru Bimbel)**:

| File | LOC | Akan dianalisis di |
|------|-----|-------------------|
| `bimbel_dashboard_screen.dart` | 785 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_service.dart` | 324 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_submenus_screen.dart` | 332 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_materi_screen.dart` | 319 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_jadwal_screen.dart` | 162 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_nilai_screen.dart` | 335 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_nilai_unified_screen.dart` | 245 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_latihan_screen.dart` | 532 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_absensi_screen.dart` | 320 | RENCANA_PERBAIKAN_GB.md |
| `bimbel_absensi_unified_screen.dart` | 244 | RENCANA_PERBAIKAN_GB.md |
