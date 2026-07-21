# Analisis & Audit Modul Guru Bimbel (GB)

## Informasi Umum

| Item | Detail |
|------|--------|
| **Kode Role** | `GB` |
| **Route** | `/bimbel` |
| **Dashboard** | `bimbel_dashboard_screen.dart` (785 baris) |
| **Jumlah File** | 10 (1 dashboard, 5 screen, 3 sub-screen, 1 service, 0 model sendiri) |
| **Service** | `bimbel_service.dart` (324 baris) — **share dengan GM** |
| **Model** | `teacher_models.dart` — **share dengan GM** |
| **Total LOC** | ~3.400 baris |

> **Catatan:** File `bimbel_submenus_screen.dart`, `bimbel_absensi_screen.dart`, dan `bimbel_nilai_screen.dart` memiliki class dengan **nama yang SAMA** (`BimbelAbsensiScreen`, `BimbelNilaiScreen`) — ini akan menyebabkan **konflik kompilasi** jika kedua file di-import bersamaan.

---

## Ringkasan Temuan

| Kategori | Jumlah | P0 | P1 | P2 |
|----------|--------|----|----|----|
| Duplikasi & Konflik | 3 | 1 | 1 | 1 |
| Schema & Query | 5 | 0 | 3 | 2 |
| Anti-Pattern | 2 | 1 | 1 | 0 |
| Hardcoded / Simulasi | 3 | 1 | 1 | 1 |
| UI/UX & Tema | 5 | 0 | 1 | 4 |
| Best Practice | 4 | 0 | 2 | 2 |
| **TOTAL** | **22** | **3** | **9** | **10** |

---

## Per File

---

### 1. Dashboard (`bimbel_dashboard_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BD1 | 536 | P2 | Warna indigo `Color(0xFF2B3674)` pada judul tab Jadwal | Ganti ke `Color(0xFF1B5E20)` |
| BD2 | 726-739 | P2 | **Dead code**: `_buildInfoLabel(String label)` — method tidak pernah dipanggil | Hapus |
| BD3 | 252 | P2 | Stat hero "Siswa: 24" dan "Avg: 85%" **hardcoded** — tidak diambil dari DB | Ambil dari query count peserta dan rata-rata skor |
| BD4 | 473-519 | P2 | "Sesi sedang berlangsung" logic: `_sessions.firstWhere(...)` — bisa crash jika tidak ada sesi live (throw `StateError`) | Ganti ke `_sessions.where(...)` + `.isNotEmpty` check |

### 2. Service (`bimbel_service.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BS1 | 2, 4 | P2 | **Duplicate import**: `package:flutter/foundation.dart` 2x | Hapus baris 4 |
| BS2 | 30 | P1 | `SELECT * FROM bimbel_programs WHERE guru_id = ?` — pakai `guru_id` (Indonesia), harus konsisten `teacher_id` | Ganti ke `teacher_id` |
| BS3 | 44-48 | P1 | `bpa.siswa_id` — pakai `siswa_id` (Indonesia), harus `student_id` | Ganti ke `student_id` |
| BS4 | 183-191 | P1 | Query `fetchProgramSummaries()`: `t.nama`, `bp.guru_id` — field Indonesia | Ganti ke `t.name`, `bp.teacher_id` |
| BS5 | 137-147 | P1 | `saveMateri()` field `judul` — Indonesia | Ganti ke `title` |
| BS6 | 145 | P2 | `INSERT INTO bimbel_materi (... judul, url, ...)` — nama kolom `judul` | Ganti ke `title`, `url` → `link_url` |
| BS7 | 154-156 | P2 | **Hard delete**: `DELETE FROM bimbel_materi WHERE id = ?` | Ganti soft delete `UPDATE ... SET is_active = 0` |
| BS8 | 294-323 | **P0** | **`_ensureBimbelTables()`** — CREATE TABLE `bimbel_meetings` dan `bimbel_questions` di runtime Flutter. Sama seperti anti-pattern di AK module. | Hapus method, DDL pindah ke `schema_lengkap_d1.sql` |

**DDL yang harus dipindah ke schema file:**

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

### 3. Submenu Screens (`bimbel_submenus_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| SB1 | 8, 24, 189 | **P0** | **Duplikasi class**: `BimbelAbsensiScreen` dan `BimbelNilaiScreen` — nama class SAMA dengan file `bimbel_absensi_screen.dart` dan `bimbel_nilai_screen.dart`. Jika kedua file di-import, kompilasi **error** | Hapus `bimbel_submenus_screen.dart` (file ini adalah versi LAMA). Semua navigasi harus pakai file yang baru (`bimbel_absensi_screen.dart`, `bimbel_nilai_screen.dart`) |
| SB2 | 59 | P1 | AppBar warna `Colors.deepPurple.shade700` — tidak konsisten | Ganti ke hijau atau tema GB yang konsisten |
| SB3 | 72 | P2 | Default status absensi `'H'` — default hadir riskan | Default null + validasi |
| SB4 | 253 | P2 | AppBar Nilai juga `Colors.deepPurple.shade700` | Ganti ke tema konsisten |

### 4. Materi Screen (`bimbel_materi_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BM1 | 182 | P2 | AppBar warna dinamis (`_typeColor`) — tidak konsisten antar tipe materi | Ganti ke tema GB konsisten |
| BM2 | 293 | P2 | Key campur: `item['judul'] ?? item['title']` | Standarisasi: semua `title` |
| BM3 | 154-161 | P1 | `_openUrl` pakai `canLaunchUrl` — deprecated di url_launcher 6.3+ | Ganti ke `launchUrl` dengan `mode: LaunchMode.externalApplication` langsung |

### 5. Jadwal Screen (`bimbel_jadwal_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BJ1 | 52 | P2 | AppBar `Colors.deepPurple.shade700` | Ganti ke tema GB konsisten |
| BJ2 | 99 | P2 | Accent color `Colors.deepPurple` di dekorasi | Ganti ke hijau |
| BJ3 | - | P2 | Tidak ada filter by month/tanggal | Tambah filter bulan |

### 6. Nilai Screen — Baru (`bimbel_nilai_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BN1 | 126 | P2 | AppBar `Colors.orange.shade700` | Ganti ke tema GB |
| BN2 | 148 | P2 | Footer `Colors.orange.shade700` | Ganti ke tema GB |
| BN3 | 81 | **P0** | `saveBimbelProgress` params: `isPresent: true` — **hardcoded true**, tidak dipengaruhi status absensi saat input nilai | Ambil status absensi dari state |
| BN4 | - | P2 | Tidak ada validasi range skor 0-100 | Tambah validasi |

### 7. Nilai Unified (`bimbel_nilai_unified_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| NU1 | 51, 76 | P2 | AppBar `Colors.orange.shade800` + program picker orange | Ganti ke tema GB |
| NU2 | 202 | P2 | **Rata-rata hardcoded**: `'84.5'` tidak diambil dari DB | Query `AVG(score)` dari `bimbel_progress` |
| NU3 | 203 | P2 | Partisipasi `'92%'` hardcoded | Ambil dari DB: `COUNT(DISTINCT student_id) / total * 100` |

### 8. Latihan/CBT (`bimbel_latihan_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BL1 | 32 | P2 | AppBar `Colors.deepPurple.shade700` | Ganti ke tema GB |
| BL2 | 143 | P2 | Tombol "Simpan Pertemuan" warna biru — tidak konsisten | Ganti ke hijau |
| BL3 | 313 | P2 | Tombol "Simpan Soal" warna orange | Ganti ke hijau |
| BL4 | 432 | P2 | ListTile leading `Colors.green` — tidak konsisten | Ganti ke tema GB |
| BL5 | 500 | P2 | Container accent `Colors.purple.shade50/700` | Ganti ke hijau |
| BL6 | - | P1 | Tidak ada validasi duplikat soal | Cek duplikat sebelum INSERT |

### 9. Absensi Screen — Baru (`bimbel_absensi_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| BA1 | 104 | P2 | AppBar `Colors.deepPurple.shade700` | Ganti ke tema GB |
| BA2 | 51 | P1 | Default `true` (hadir) — riskan guru lupa | Default null, validasi sebelum save |
| BA3 | 123 | P2 | Summary bar `Colors.deepPurple.shade700` | Ganti ke tema GB |
| BA4 | - | P2 | Tidak ada filter tanggal sesi | Tambah date picker |

### 10. Absensi Unified (`bimbel_absensi_unified_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| AU1 | 51, 76 | P2 | AppBar `Colors.green.shade700` (ini satu-satunya screen yang pakai hijau) | Pertahankan hijau ✅ — jadikan standar tema GB |
| AU2 | 201 | P2 | **Statistik hardcoded**: `'95%'` — rata-rata kehadiran | Ambil dari DB |
| AU3 | 203 | P2 | **Hardcoded**: `'Budi Santoso'` — siswa paling rajin | Query dari DB: `student dengan kehadiran tertinggi` |
| AU4 | 199 | P2 | `'${_sessions.length}'` — ini total sesi, bukan sesi yang sudah dinilai | Filter hanya sesi yang sudah ada data absensi |

---

## Isu Duplikasi Screen (KRITIS)

**Masalah:** Ada **3 file** yang mendefinisikan class dengan nama yang SAMA:

| Class Name | File 1 (LAMA) | File 2 (BARU) | File 3 (BARU) |
|------------|---------------|---------------|---------------|
| `BimbelAbsensiScreen` | `bimbel_submenus_screen.dart:8` | `bimbel_absensi_screen.dart:4` | — |
| `BimbelNilaiScreen` | `bimbel_submenus_screen.dart:189` | — | `bimbel_nilai_screen.dart:4` |

**Rekomendasi:** Hapus `bimbel_submenus_screen.dart` (versi lama dengan fitur terbatas). Arahkan semua navigasi ke file baru:
- `bimbel_absensi_screen.dart` (fitur lengkap: input + riwayat + summary)
- `bimbel_nilai_screen.dart` (fitur lengkap: input + rekap + score color)

**Update navigasi di `bimbel_nilai_unified_screen.dart:180` dan `bimbel_absensi_unified_screen.dart:179`:**  
Sudah benar mengarah ke file baru ✅ — tidak perlu perubahan.

---

## Isu Tema/Warna

| Halaman | Warna Tema | Baris |
|---------|-----------|-------|
| Dashboard | Hijau ✅ | 39-43 |
| BimbelAbsensiUnified | `Colors.green.shade700` ✅ | 51 |
| BimbelNilaiUnified | `Colors.orange.shade800` ❌ | 51 |
| BimbelLatihanUnified | `Colors.deepPurple.shade700` ❌ | 32 |
| BimbelJadwal | `Colors.deepPurple.shade700` ❌ | 52 |
| BimbelSubmenus (LAMA) | `Colors.deepPurple.shade700` ❌ | 59, 253 |
| BimbelAbsensiScreen (BARU) | `Colors.deepPurple.shade700` ❌ | 104 |
| BimbelNilaiScreen (BARU) | `Colors.orange.shade700` ❌ | 126 |

**Hanya 2 dari 8 screen yang pakai hijau. Sisanya pakai warna random (deepPurple, orange, biru).**

**Standar tema yang disarankan untuk GB:** Hijau (`#2E7D32`, `#1B5E20`) — konsisten dengan dashboard. Atau jika ingin berbeda dari GM, bisa pakai **teal** (`#00897B`, `#00695C`).

---

## Ringkasan Query Bermasalah

| File:Baris | Query (Salah) | Masalah |
|------------|---------------|---------|
| `bimbel_service.dart:30` | `WHERE guru_id = ?` | Field `guru_id` (harus `teacher_id`) |
| `bimbel_service.dart:46` | `bpa.siswa_id` | Field `siswa_id` (harus `student_id`) |
| `bimbel_service.dart:183` | `t.nama as teacher_name` | Field `nama` (harus `name`) |
| `bimbel_service.dart:190` | `bp.guru_id` | Field `guru_id` (harus `teacher_id`) |
| `bimbel_service.dart:145` | `judul, url` | Field Indonesia (harus `title, link_url`) |

---

## Prioritas Perbaikan

### P0 (Critical)
1. **BS8** — `_ensureBimbelTables()` CREATE TABLE di runtime — HAPUS
2. **SB1** — Duplikasi class `BimbelAbsensiScreen` dan `BimbelNilaiScreen` — hapus file lama
3. **BN3** — `isPresent: true` hardcoded saat save nilai — tidak sesuai status absensi real

### P1 (High)
1. **BS2-BS6** — Query pakai field Indonesia (`guru_id`, `siswa_id`, `nama`, `judul`)
2. **BD3, NU2, NU3, AU2, AU3** — Statistik hardcoded (siswa: 24, avg: 85%, 95%, Budi Santoso)
3. **SB2, BN1, BN2, BA1, BA3, BL1, BJ1** — Warna tema tidak konsisten (7+ screen warna beda)
4. **BA2, SB3** — Default 'hadir' untuk absensi
5. **BM3** — `canLaunchUrl` deprecated

### P2 (Medium)
1. **BD2** — Dead code `_buildInfoLabel`
2. **BD4** — `firstWhere` bisa crash
3. **BS7** — Hard delete materi
4. **BS1** — Duplicate import
5. **BJ3, BA4** — Tidak ada filter tanggal
6. **BN4** — Tidak ada validasi range nilai
7. **BL6** — Tidak ada validasi duplikat soal
