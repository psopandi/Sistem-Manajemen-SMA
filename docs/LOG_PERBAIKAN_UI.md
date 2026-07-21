# Log Perbaikan UI — Sistem Informasi Madrasah

> **Periode:** Juli 2026  
> **Scope:** Superadmin (SA), Waka Kurikulum (WK), Operator (OT)  
> **Prioritas:** P0 – P3

---

## 1. OT — Analisis & Rencana Perbaikan

| Dokumen | Keterangan |
|---|---|
| `docs/ANALISIS_OT.md` | 25 temuan: 5 P0, 8 P1, 12 P2 |
| `docs/RENCANA_PERBAIKAN_OT.md` | 5 fase, 14 hari |

---

## 2. SA — P1 DataTable + Sorting

### 2.1 User Management Screen
- **File:** `user_management_screen.dart`
- **Perubahan:**
  - Card-based list → `DataTable` dengan sorting di kolom Nama, Email, Role, Status, Terdaftar
  - `MaterialStateProperty` → `WidgetStateProperty`
  - Zebra striping baris genap/ganjil
  - Search bar filter by nama/email
  - Sinkronisasi `_sort` method via `_onSortUser`

### 2.2 Monitoring Screen
- **File:** `monitoring_screen.dart`
- **Perubahan:**
  - `_buildLogCard` dan `_buildSimpleRow` → `DataTable` dengan sorting
  - Pencarian log by keyword
  - Warna status (success hijau, error merah, warning orange)

### 2.3 Db Diagnostic Screen
- **File:** `db_diagnostic_screen.dart`
- **Perubahan:**
  - `_buildDiagnosticRow` → `DataTable` dengan search + sorting
  - Status badge (Connected/Error)
  - Filter tabel by nama

---

## 3. WK — P1 DataTable + Sorting + Search

### 3.1 Monitoring Akademik
- **File:** `wakakur_monitoring_akademik.dart`
- **Perubahan:**
  - `_buildSimpleRow` → `DataTable` (3 tabel: per-kelas, per-guru, per-mapel)
  - Sorting di semua kolom
  - Search bar filter
  - Shimmer loading state
  - `MaterialStateProperty` → `WidgetStateProperty`

### 3.2 Master Akademik
- **File:** `wakakur_master_akademik.dart`
- **Perubahan:**
  - Semester DataTable + Jurusan DataTable dengan search + sorting
  - `_buildSemesterRow` konsolidasi
  - Loading state improved
  - `MaterialStateProperty` → `WidgetStateProperty`

### 3.3 Rapor
- **File:** `wakakur_rapor.dart`
- **Perubahan:**
  - Leger DataTable: sorting 3 kolom (Nama, per-Mapel, Rata-rata)
  - Search bar cari siswa by nama
  - Badge warna nilai: hijau (≥75) / merah (<75)
  - Badge biru untuk rata-rata
  - Empty state: icon + text, beda pesan untuk kosong vs pencarian tak ditemukan
  - Zebra striping via `WidgetStateProperty`

### 3.4 Laporan Bimbel
- **File:** `wakakur_laporan_bimbel.dart`
- **Perubahan:**
  - Teacher table: sorting 4 kolom + search bar (muncul saat ≥5 item)
  - Student progress: GridView → `DataTable` + progress bar per program
  - Warna progress bar: teal (≥85%), orange (≥60%), red (<60%)
  - Empty state: icon + text di white card
  - Loading state container

---

## 4. WK — P2 DataTable + Batch Action Aman

### 4.1 Kenaikan Kelas
- **File:** `wakakur_kenaikan.dart`
- **Perubahan:**
  - Tab 2 (Proses Naik): Card + Switch → `DataTable` + Checkbox
  - **Selection state aman:** `Set<String> _selectedStudentIds` — tidak mutasi data map
  - Sorting 5 kolom: Nama, NIS, Hadir%, Gagal, Rekomendasi
  - Selected row highlight
  - Batch action: `Pilih Semua (N)` / `Kosongkan (N)` — label dinamis
  - Eksekusi massal: baca dari `_selectedStudentIds.toList()`, bukan `e['manual_status']`
  - Reset selection tiap reload data
  - Tab 3 (Alumni): Card list → `DataTable` + sorting 3 kolom
  - Empty state: icon school + text

---

## 5. WK — P3 Polish Visual Grid & Shimmer

### 5.1 Jadwal Mengajar
- **File:** `wakakur_jadwal_mengajar.dart`
- **DILARANG:** `_currentSchedule` — tidak disentuh
- **Perubahan:**
  - `_buildShimmerGrid()` — loading state dengan spinner + teks di white card
  - `_buildStepperIndicator()` — visual 4-step: Semester → Level → Kelas → Hari
    - Icon check circle / radio button
    - Connector line antar step
    - Warna dinamis sesuai status terisi
  - `DataTable`:
    - `MaterialStateProperty` → `WidgetStateProperty`
    - `TableBorder` custom (hanya garis horizontal)
    - Zebra striping (baris genap teal 15%, baris break orange 30%)
    - Lebar kolom fixed: 110px waktu / 150px kelas
  - Drag target:
    - `Container` → `AnimatedContainer` (150ms)
    - Icon book + subject name
    - Cancel icon lebih kecil (14px)
    - Hover candidate: `add_circle` icon
  - Sidebar:
    - `CircleAvatar` icon mapel
    - Subtitle "N guru"
    - Border radius 10px
    - Header dengan `borderRadius` bottom-left

### 5.2 Jadwal Ujian
- **File:** `wakakur_jadwal_ujian.dart`
- **DILARANG:** `_examSchedule`, `_ensureTableExists` — tidak disentuh
- **Perubahan:**
  - `DataTable`:
    - `MaterialStateProperty` → `WidgetStateProperty`
    - `TableBorder` custom
    - Zebra striping (baris genap orange 15%)
    - Lebar kolom fixed: 130px sesi / 170px ruang
    - Session time: badge grey
  - Drag target:
    - `Container` → `AnimatedContainer` (150ms)
    - Dot indicator orange untuk pengawas
    - Hover candidate: `add_circle` icon
    - Cancel icon lebih kecil (12px)
  - Column headers:
    - `SizedBox` wrapper + `padding: EdgeInsets.zero` + `maxConstraints`
    - Room header: `Expanded` + `TextOverflow.ellipsis`
  - Inventory loading: conditional `CircularProgressIndicator` saat data kosong
  - `onAccept` → `onAcceptWithDetails` (fix deprecation)

---

## Ringkasan File yang Dimodifikasi

| # | File | Prioritas | Jenis Perubahan |
|---|---|---|---|
| 1 | `wakakur_monitoring_akademik.dart` | P1 | DataTable + Search + Shimmer |
| 2 | `wakakur_master_akademik.dart` | P1 | DataTable + Search + Sort |
| 3 | `wakakur_rapor.dart` | P1 | DataTable + Search + Sort + Badge |
| 4 | `wakakur_laporan_bimbel.dart` | P1 | DataTable + Search + Sort + Progress |
| 5 | `wakakur_kenaikan.dart` | P2 | DataTable + Batch + Safe Selection |
| 6 | `wakakur_jadwal_mengajar.dart` | P3 | Shimmer + Stepper + Grid Polish |
| 7 | `wakakur_jadwal_ujian.dart` | P3 | Shimmer + Grid Polish |
| 8 | `user_management_screen.dart` | P1 | DataTable + Sort + Search |
| 9 | `monitoring_screen.dart` | P1 | DataTable + Sort |
| 10 | `db_diagnostic_screen.dart` | P1 | DataTable + Sort + Search |
| 11 | `docs/ANALISIS_OT.md` | P0 | 25 temuan audit |
| 12 | `docs/RENCANA_PERBAIKAN_OT.md` | P0 | 5 fase, 14 hari |
