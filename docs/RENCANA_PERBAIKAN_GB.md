# Rencana Perbaikan Modul Guru Bimbel (GB)

## Ringkasan

Modul GB mencakup **10 file** (Dashboard, 3 sub-screen duplikat, 5 presentation screen, 1 service). Modul ini **share service + model** dengan GM.

**Temuan kritis:** CREATE TABLE di runtime (`_ensureBimbelTables()`), duplikasi class screen yang menyebabkan konflik kompilasi, 7 dari 8 screen punya warna tema berbeda, query pakai field Indonesia, dan statistik hardcoded.

Dokumen ini merinci **~22 item perbaikan** dalam 4 fase.

---

## Fase 0 — Perbaikan Darurat (P0, 2 hari)

### 0.1 Hapus `_ensureBimbelTables()` — CREATE TABLE Runtime Berbahaya

**File:** `bimbel_service.dart:294-323`

```dart
// HAPUS method _ensureBimbelTables() SELURUHNYA (baris 294-323)

// Hapus juga pemanggilannya di:
// - bimbel_service.dart:233  → await _ensureBimbelTables();
// - bimbel_service.dart:247  → await _ensureBimbelTables();
// - bimbel_service.dart:270  → await _ensureBimbelTables();
// - bimbel_service.dart:284  → await _ensureBimbelTables();
```

**DDL pindahkan ke `schema_lengkap_d1.sql`:**

```sql
CREATE TABLE IF NOT EXISTS bimbel_meetings (
    id TEXT PRIMARY KEY,
    program_id TEXT,
    meeting_number TEXT,
    title TEXT,
    drive_url TEXT,
    zoom_url TEXT,
    video_url TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (program_id) REFERENCES bimbel_programs(id)
);

CREATE TABLE IF NOT EXISTS bimbel_questions (
    id TEXT PRIMARY KEY,
    program_id TEXT,
    type TEXT CHECK (type IN ('pg', 'essai', 'listening')),
    question_text TEXT NOT NULL,
    options_format TEXT,
    options_json TEXT,
    correct_answer TEXT,
    audio_url TEXT,
    time_limit_seconds INTEGER DEFAULT 60,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (program_id) REFERENCES bimbel_programs(id)
);
```

### 0.2 Hapus Duplikasi Screen — Konflik Kompilasi

**File duplikat:** `bimbel_submenus_screen.dart` — berisi class `BimbelAbsensiScreen` dan `BimbelNilaiScreen` yang **nama class-nya SAMA** dengan file baru.

**Tindakan:** Hapus `bimbel_submenus_screen.dart`

```bash
Remove-Item -LiteralPath "lib/features/teacher/bimbel_submenus_screen.dart"
```

**Verifikasi import di file lain:**
- `bimbel_nilai_unified_screen.dart:4` — `import '../bimbel_submenus_screen.dart';` → **ganti** ke `import 'bimbel_nilai_screen.dart';`
- `bimbel_absensi_unified_screen.dart:4` — `import '../bimbel_submenus_screen.dart';` → **ganti** ke `import 'bimbel_absensi_screen.dart';`

```dart
// bimbel_nilai_unified_screen.dart:4
// SEBELUM:
import '../bimbel_submenus_screen.dart';
// SESUDAH:
import 'bimbel_nilai_screen.dart';

// bimbel_absensi_unified_screen.dart:4
// SEBELUM:
import '../bimbel_submenus_screen.dart';
// SESUDAH:
import 'bimbel_absensi_screen.dart';
```

### 0.3 Fix `isPresent: true` Hardcoded — Ambil Status Absensi Real

**File:** `bimbel_nilai_screen.dart:81`

```dart
// SEBELUM (SALAH — hardcoded true):
await _service.saveBimbelProgress(
  sessionId: widget.sessionId,
  studentId: sid,
  isPresent: true,  // ← HARCODED! Tidak peduli siswa hadir atau tidak
  score: score,
  notes: notes,
);

// SESUDAH (BENAR — ambil dari state absensi):
// 1. Tambah field di state untuk menyimpan status hadir
bool _isPresentMode = false; // atau bisa dari data yang sudah ada

// 2. Saat save, cek apakah siswa punya data absensi
final existingAbsensi = await _service.fetchSessionProgress(widget.sessionId);
final absenData = existingAbsensi.firstWhere(
  (pr) => pr['student_id'] == sid, orElse: () => {});
final isPresent = absenData.isNotEmpty 
  ? (absenData['is_present'] == 1 || absenData['is_present'] == true)
  : true; // fallback true hanya jika tidak ada data absensi

await _service.saveBimbelProgress(
  sessionId: widget.sessionId,
  studentId: sid,
  isPresent: isPresent,
  score: score,
  notes: notes,
);
```

### 0.4 Fix `guru_id` → `teacher_id` (Query Service)

**File:** `bimbel_service.dart`

| Baris | Query (Salah) | Perbaikan |
|-------|---------------|-----------|
| 30 | `WHERE guru_id = ?` | `WHERE teacher_id = ?` |
| 46 | `bpa.siswa_id` | `bpa.student_id` |
| 183 | `t.nama as teacher_name` | `t.name as teacher_name` |
| 190 | `bp.guru_id = t.id` | `bp.teacher_id = t.id` |
| 145 | `judul, url` | `title, link_url` |

### 0.5 Fix Duplicate Import

**File:** `bimbel_service.dart:2,4`

```dart
// Hapus baris 4: import 'package:flutter/foundation.dart'; (duplikat)
```

---

## Fase 1 — Standardisasi Tema GB (P1, 2 hari)

### 1.1 Pilih Warna Tema GB

**Dashboard** sudah pakai hijau. Tapi karena GB dan GM beda role, saran: **Teal** (`#00897B`, `#00695C`, `#4DB6AC`) agar berbeda dari GM (hijau) tapi tetap dalam spektrum yang serasi.

Alternatif: tetap **hijau** (`#2E7D32`) konsisten dengan dashboard.

**Pilih salah satu dan seragamkan di semua screen GB.**

### 1.2 Update Semua Screen ke Tema Seragam

| File | Baris | Warna Sekarang | Ganti ke (Teal) | Ganti ke (Hijau) |
|------|-------|----------------|-----------------|------------------|
| `bimbel_jadwal_screen.dart` | 52, 99 | `deepPurple` | `teal.shade700` | `#2E7D32` |
| `bimbel_materi_screen.dart` | 182 | `_typeColor` (dinamis) | `teal.shade700` | `#2E7D32` |
| `bimbel_nilai_screen.dart` | 126, 148 | `orange.shade700` | `teal.shade700` | `#2E7D32` |
| `bimbel_nilai_unified_screen.dart` | 51, 76 | `orange.shade800` | `teal.shade800` | `#1B5E20` |
| `bimbel_latihan_screen.dart` | 32, 143, 313 | `deepPurple`/biru/orange | `teal` | `#2E7D32` |
| `bimbel_absensi_screen.dart` | 104, 123 | `deepPurple` | `teal.shade700` | `#2E7D32` |
| `bimbel_absensi_unified_screen.dart` | 51, 76 | `green.shade700` (sudah OK) | `teal.shade700` | (pertahankan) |

### 1.3 Buat Konstanta Warna Global untuk GB

**Buat file:** `lib/features/teacher/gb_theme.dart`

```dart
import 'package:flutter/material.dart';

class GbTheme {
  static const Color primary = Color(0xFF00897B);    // teal 600
  static const Color light = Color(0xFF4DB6AC);      // teal 300
  static const Color dark = Color(0xFF00695C);       // teal 800
  static const Color accent = Color(0xFFFFC107);     // yellow
}
```

**Update semua file GB:**  
`import '../gb_theme.dart'` dan ganti semua warna hardcoded dengan `GbTheme.primary`, `GbTheme.dark`, dll.

---

## Fase 2 — Fix Logic & Query (P1, 2 sprint)

### 2.1 Fix Statistik Hardcoded → Query Real

**File:** `bimbel_dashboard_screen.dart:251-252`

```dart
// SEBELUM:
_buildHeroStat('Siswa', '24', Icons.people_outline),
_buildHeroStat('Avg', '85%', Icons.star_outline),

// SESUDAH — tambah method di BimbelService:
Future<Map<String, dynamic>> fetchDashboardStats(String teacherId) async {
  final studentCount = await _d1Service.query("""
    SELECT COUNT(DISTINCT bpa.student_id) as count
    FROM bimbel_participants bpa
    JOIN bimbel_programs bp ON bpa.program_id = bp.id
    WHERE bp.teacher_id = ? AND bpa.status = 'active'
  """, params: [teacherId]);

  final avgScore = await _d1Service.query("""
    SELECT COALESCE(AVG(bp.score), 0) as avg
    FROM bimbel_progress bp
    JOIN bimbel_sessions bs ON bp.session_id = bs.id
    WHERE bs.teacher_id = ?
  """, params: [teacherId]);

  return {
    'studentCount': studentCount.first['count'] ?? 0,
    'avgScore': (avgScore.first['avg'] ?? 0).toDouble(),
  };
}
```

**File:** `bimbel_nilai_unified_screen.dart:202`

```dart
// SEBELUM:
_buildStatCard('Rata-rata Nilai Program', '84.5', ...),

// SESUDAH:
final avgScore = await _service.fetchProgramAvgScore(_selectedProgram!['id']);
_buildStatCard('Rata-rata Nilai Program', avgScore.toStringAsFixed(1), ...),
```

**File:** `bimbel_absensi_unified_screen.dart:201-203`

```dart
// SEBELUM:
_buildStatCard('Rata-rata Kehadiran', '95%', ...),
_buildStatCard('Siswa Paling Rajin', 'Budi Santoso', ...),

// SESUDAH:
final stats = await _service.fetchAttendanceStats(_selectedProgram!['id']);
_buildStatCard('Rata-rata Kehadiran', '${stats['avgAttendance'].toStringAsFixed(0)}%', ...),
_buildStatCard('Siswa Paling Rajin', stats['topStudent'] ?? '-', ...),
```

### 2.2 Fix Default 'Hadir' → Validasi Wajib Isi

**File:** `bimbel_absensi_screen.dart:51` dan `bimbel_submenus_screen.dart:72` (jika belum dihapus)

```dart
// SEBELUM — default true:
att[p['student_id']] = existing.isNotEmpty
    ? (existing['is_present'] == 1 || existing['is_present'] == true)
    : true; // ← default HADIR

// SESUDAH — default null (belum diisi):
att[p['student_id']] = existing.isNotEmpty
    ? (existing['is_present'] == 1 || existing['is_present'] == true)
    : null; // ← belum diisi
```

**Tambah validasi sebelum save:**

```dart
Future<void> _saveAbsensi() async {
  // Validasi: pastikan semua siswa sudah diisi
  final belumDiisi = _attendance.entries.where((e) => e.value == null).toList();
  if (belumDiisi.isNotEmpty) {
    _showSnack('${belumDiisi.length} siswa belum dipilih statusnya');
    return;
  }
  // ... lanjut save
}
```

### 2.3 Fix `firstWhere` Crash di Live Session

**File:** `bimbel_dashboard_screen.dart:474`

```dart
// SEBELUM (bisa crash):
final liveSession = _sessions.firstWhere(
  (s) => DateTime.now().isAfter(s.sessionDate) && 
         DateTime.now().isBefore(s.sessionDate.add(Duration(minutes: s.durationMinutes)))
);

// SESUDAH (safe):
final liveSessions = _sessions.where(
  (s) => DateTime.now().isAfter(s.sessionDate) && 
         DateTime.now().isBefore(s.sessionDate.add(Duration(minutes: s.durationMinutes)))
).toList();

if (liveSessions.isNotEmpty) {
  final liveSession = liveSessions.first;
  // tampilkan card
}
```

### 2.4 Fix Hard Delete Materi → Soft Delete

**File:** `bimbel_service.dart:154-156`

```dart
// SEBELUM:
Future<void> deleteMateri(String id) async {
  await _d1Service.query("DELETE FROM bimbel_materi WHERE id = ?", params: [id]);
}

// SESUDAH:
Future<void> deleteMateri(String id) async {
  await _d1Service.query("UPDATE bimbel_materi SET is_active = 0 WHERE id = ?", params: [id]);
}
```

**Tambah kolom `is_active` di DDL:**

```sql
ALTER TABLE bimbel_materi ADD COLUMN is_active INTEGER DEFAULT 1;
```

### 2.5 Validasi Duplikat Soal

**File:** `bimbel_latihan_screen.dart` — `_TambahSoalCBT._save()`

```dart
Future<void> _save() async {
  // ... validasi existing ...

  // Cek duplikat soal
  final existing = await _service.fetchQuestions(widget.programId);
  final isDuplicate = existing.any((q) =>
    q['question_text']?.toString().toLowerCase() == _questionCtrl.text.toLowerCase().trim()
  );
  if (isDuplicate) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Soal sudah ada, masukkan soal yang berbeda')),
    );
    return;
  }

  // ... lanjut save
}
```

---

## Fase 3 — UI/UX & Fitur Tambahan (P2, 2 sprint)

### 3.1 Dashboard
| Item | Detail |
|------|--------|
| **Statistik real** | Ambil dari DB (Fase 2.1) |
| **Live session safe** | Fix `firstWhere` crash (Fase 2.3) |
| **Dead code** | Hapus `_buildInfoLabel` (baris 726-739) |

### 3.2 Jadwal
| Item | Detail |
|------|--------|
| **Filter bulan** | Dropdown filter bulan/tahun |
| **Filter status** | Tampilkan sesi mendatang vs sudah lewat |

### 3.3 Absensi
| Item | Detail |
|------|--------|
| **Default null** | Tidak ada default hadir (Fase 2.2) |
| **Riwayat per siswa** | Tampilkan riwayat kehadiran per siswa |
| **Export Excel** | Download rekap absensi |

### 3.4 Nilai
| Item | Detail |
|------|--------|
| **Range 0-100** | Validasi input nilai |
| **Grafik** | Tambah grafik perkembangan nilai per sesi |
| **Rata-rata real** | Query dari DB (Fase 2.1) |

### 3.5 Materi & Latihan
| Item | Detail |
|------|--------|
| **Tema konsisten** | Ganti ke teal/hijau (Fase 1) |
| **Validasi duplikat soal** | Cek sebelum INSERT (Fase 2.5) |
| **Soft delete** | Untuk hapus materi (Fase 2.4) |

### 3.6 Standardisasi Model Key
| Key (Lama) | Key (Baru) | File |
|------------|------------|------|
| `guru_id` | `teacher_id` | `bimbel_service.dart` |
| `siswa_id` | `student_id` | `bimbel_service.dart` |
| `nama` | `name` | `bimbel_service.dart` |
| `judul` | `title` | `bimbel_service.dart` |
| `url` | `link_url` | `bimbel_service.dart` |

---

## Ringkasan Timeline

```
Fase 0 (P0 — Darurat) ─────────────── 2 hari
  │  0.1 Hapus _ensureBimbelTables() + pindah DDL
  │  0.2 Hapus bimbel_submenus_screen.dart + fix import
  │  0.3 Fix isPresent:true hardcoded
  │  0.4 Fix guru_id/siswa_id/nama/judul → teacher_id/student_id/name/title
  │  0.5 Hapus duplicate import
  │
Fase 1 (P1 — Tema) ─────────────────── 2 hari
  │  1.1 Pilih tema GB (Teal atau Hijau)
  │  1.2 Update 7 screen ke tema seragam
  │  1.3 Buat GbTheme constants
  │
Fase 2.1-2.2 (P1 — Logic Fix) ─────── 2 sprint (4 hari)
  │  2.1 Fix statistik hardcoded → query real
  │  2.2 Fix default hadir + validasi
  │
Fase 2.3-2.5 (P1 — Service Fix) ───── 1 sprint (2 hari)
  │  2.3 Fix firstWhere crash
  │  2.4 Hard delete → soft delete
  │  2.5 Validasi duplikat soal
  │
Fase 3 (P2 — UI/UX & Fitur) ───────── 2 sprint (4 hari)
  │  Dashboard, Jadwal, Absensi, Nilai, Materi, Model keys
  │
```

**Total:** ~14 hari efektif (3 minggu)

---

## Daftar File yang Diubah

| Aksi | File | Fase |
|------|------|------|
| Hapus | `bimbel_submenus_screen.dart` | 0 |
| Edit | `bimbel_dashboard_screen.dart` | 0, 2, 3 |
| Edit | `bimbel_service.dart` | 0, 1, 2 |
| Edit | `bimbel_materi_screen.dart` | 0, 1, 3 |
| Edit | `bimbel_jadwal_screen.dart` | 1, 3 |
| Edit | `bimbel_nilai_screen.dart` | 0, 1, 2 |
| Edit | `bimbel_nilai_unified_screen.dart` | 1, 2, 3 |
| Edit | `bimbel_latihan_screen.dart` | 1, 2, 3 |
| Edit | `bimbel_absensi_screen.dart` | 1, 2, 3 |
| Edit | `bimbel_absensi_unified_screen.dart` | 1, 2, 3 |
| Edit | `schema_lengkap_d1.sql` | 0 |
| Baru | `gb_theme.dart` | 1 |

**Total:** 10 file edit + 1 hapus + 1 baru + 1 schema = **13 file affected**
