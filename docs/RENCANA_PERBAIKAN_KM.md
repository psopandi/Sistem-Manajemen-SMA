# Rencana Perbaikan Modul Kepala Madrasah (KM)

## Ringkasan

Modul KM saat ini mencakup 4 halaman (Dashboard Utama, Laporan Akademik, Laporan Keuangan, Pengumuman) + 2 komponen bersama (Sidebar, TopBar). Bersifat **99% view-only** dengan satu write operation (buat pengumuman). Dokumen ini merinci perbaikan berdasarkan temuan audit kode.

---

## Daftar Temuan & Perbaikan

### A. Masalah Infrastruktur (Prioritas Tinggi)

| ID | Temuan | File:Baris | Perbaikan | Estimasi |
|----|--------|------------|-----------|----------|
| A1 | **Nama tabel tidak konsisten**: `kelas`/`guru`/`siswa` vs `classes`/`teachers`/`students` | `headmaster_academic_report.dart:33-46`, `headmaster_finance_report.dart:37` | Seragamkan semua query pakai nama tabel dari schema (`classes`, `teachers`, `students`, `pembayaran_spp`, dll) | 1 hari |
| A2 | **Tidak ada server-side RBAC enforcement** | `worker-api/src/index.js:handleQuery` | Middleware worker validasi token + role sebelum eksekusi SQL (Fase 1.3 RPB) | 3 hari |
| A3 | **Tidak ada auto-refresh / periodic refresh** | Semua halaman KM | Tambah `Timer.periodic` (30-60 detik) atau pull-to-refresh pada dashboard | 1 hari |

---

### B. Dashboard Utama (`headmaster_dashboard_screen.dart`)

#### B.1 Data Hardcoded / Tidak Akurat

| ID | Temuan | Baris | Perbaikan |
|----|--------|-------|-----------|
| B1.1 | `_avgAttendance = 0.0` hardcoded | 28 | Query: `SELECT ROUND(AVG(CASE WHEN status = 'hadir' THEN 100.0 ELSE 0 END), 1) FROM attendance` |
| B1.2 | `'0%'` untuk ketuntasan | 227 | Query: `SELECT ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM students WHERE is_active = 1), 0) FROM student_grades WHERE score >= 75` |
| B1.3 | Pemasaran hanya bulan ini tanpa konteks | 68-77 | Tambah total tahun berjalan + perbandingan bulan lalu |
| B1.4 | Tidak ada error handling per stat card | 58-78 | Isolasi error per query agar 1 gagal tidak merusak seluruh dashboard |

#### B.2 Visual & UX

| ID | Temuan | Baris | Perbaikan |
|----|--------|-------|-----------|
| B2.1 | Info card "Monitoring Real-Time" dekoratif | 287-361 | Ganti jadi widget dengan data real: ringkasan aktivitas hari ini, guru aktif, dll |
| B2.2 | Tidak ada grafik/chart | - | Tambah grafik pemasukan 6 bulan (line chart) + ketuntasan per kelas (bar chart) — paket `fl_chart` |
| B2.3 | Data hanya di-load di initState | 48-51 | Tambah pull-to-refresh + auto-refresh tiap 60 detik |
| B2.4 | Tidak ada last-updated timestamp | - | Tampilkan "Terakhir diperbarui: 14:32:15" di bawah header |

---

### C. Laporan Akademik (`headmaster_academic_report.dart`)

#### C.1 Data & Query

| ID | Temuan | Baris | Perbaikan |
|----|--------|-------|-----------|
| C1.1 | Query pakai `kelas`/`guru`/`siswa` (tabel tidak ada) | 33-46 | Ganti ke `classes` LEFT JOIN `teachers`, `SELECT COUNT(*) FROM students` |
| C1.2 | Tombol "Detail" onPressed kosong | 129 | Navigasi ke `km_detail_kelas_screen.dart` (halaman baru) |
| C1.3 | Tidak ada data akademik riil | 107-138 | Tambah kolom: Jumlah Siswa, Rata-rata Nilai, % Ketuntasan, % Kehadiran |
| C1.4 | Tidak ada filter/pencarian | - | Tambah dropdown filter tahun ajaran + semester |

#### C.2 Halaman Detail Kelas Baru (`km_detail_kelas_screen.dart`)

Halaman baru ketika KM tap "Detail" pada baris kelas:

- **Header:** Nama Kelas + Wali Kelas
- **Tab 1 — Siswa:** Daftar siswa + NIS
- **Tab 2 — Nilai:** Rata-rata nilai per mapel untuk kelas tersebut
- **Tab 3 — Absensi:** Rekap kehadiran per siswa (Hadir/Sakit/Izin/Alpha)
- **Tab 4 — Keuangan:** Status pembayaran SPP siswa di kelas tersebut

| Elemen | Sumber Data |
|--------|-------------|
| Daftar siswa | `SELECT * FROM students WHERE class_id = ?` |
| Rata-rata nilai per mapel | `SELECT sub.name, AVG(sg.score) FROM student_grades sg JOIN subjects sub ON sg.subject_id = sub.id WHERE sg.student_id IN (SELECT id FROM students WHERE class_id = ?) GROUP BY sub.id` |
| Rekap absensi | `SELECT status, COUNT(*) FROM attendance WHERE student_id IN (SELECT id FROM students WHERE class_id = ?) GROUP BY status` |
| Status SPP | `SELECT s.nama, p.month, p.amount, p.paid_at FROM pembayaran_spp p JOIN students s ON p.student_id = s.id WHERE s.class_id = ? ORDER BY p.paid_at DESC` |

---

### D. Laporan Keuangan (`headmaster_finance_report.dart`)

| ID | Temuan | Baris | Perbaikan |
|----|--------|-------|-----------|
| D1 | Nama tabel `pembayaran_spp` join `siswa` | 37 | Ganti `siswa` → `students` |
| D2 | "Target Bulanan" hardcoded `'-'` | 98 | Ambil dari tabel `system_settings` atau `budget_targets` (tabel baru) |
| D3 | Hanya 10 transaksi SPP terakhir | 40 | Tambah filter periode (bulan/tahun) + pagination |
| D4 | Tidak ada data pengeluaran | - | Tambah `operational_expenses` + `other_fees` ke laporan |
| D5 | Tidak ada grafik | - | Tambah bar chart pemasukan vs pengeluaran per bulan (6 bulan) |

**Perbaikan query laporan keuangan:**

```sql
-- Pemasukan bulan ini (SPP)
SELECT COALESCE(SUM(amount), 0) FROM pembayaran_spp WHERE paid_at LIKE 'YYYY-MM%'
UNION ALL
-- Pengeluaran bulan ini
SELECT COALESCE(SUM(amount), 0) FROM operational_expenses WHERE tanggal LIKE 'YYYY-MM%'
```

**Tabel baru:**

```sql
CREATE TABLE budget_targets (
    id TEXT PRIMARY KEY,
    bulan INTEGER NOT NULL,
    tahun INTEGER NOT NULL,
    target_amount REAL DEFAULT 0,
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(bulan, tahun)
);
```

---

### E. Pengumuman (`headmaster_announcement.dart`)

| ID | Temuan | Baris | Perbaikan |
|----|--------|-------|-----------|
| E1 | Tidak bisa edit/hapus pengumuman | - | Tambah ikon titik tiga (⋮) di card → menu Edit / Hapus |
| E2 | Target terbatas: ALL/GM/OT | 183-189 | Tambah opsi: WK, AK, GB, per kelas, per tingkat |
| E3 | Tidak ada notifikasi ke target | - | Integrasi dengan sistem notifikasi (Fase 4 RPB) |
| E4 | `createdBy` tidak disimpan di DB | 211 | Tambah kolom `created_by` di tabel `announcements` |
| E5 | Tidak ada scheduled / draft publish | - | Tambah kolom `scheduled_at`, `status (draft/published)` |
| E6 | Card terpotong 3 baris, tidak bisa lihat detail | 149 | Tap card → halaman detail `announcement_detail_screen.dart` |
| E7 | Tidak ada filter/jenis pengumuman | - | Tambah kategori: Informasi, Kegiatan, Teguran, Lainnya |

**Perubahan tabel `announcements`:**

```sql
ALTER TABLE announcements ADD COLUMN created_by TEXT;
ALTER TABLE announcements ADD COLUMN category TEXT DEFAULT 'informasi';
ALTER TABLE announcements ADD COLUMN status TEXT DEFAULT 'published';
ALTER TABLE announcements ADD COLUMN scheduled_at DATETIME;
ALTER TABLE announcements ADD COLUMN updated_at DATETIME;
```

---

### F. Komponen Bersama

| ID | Temuan | File | Perbaikan |
|----|--------|------|-----------|
| F1 | Tidak ada badge notifikasi | `shared_sidebar.dart`, `shared_top_bar.dart` | Tambah notifikasi bell icon + unread count di TopBar |
| F2 | Warna teks judul indigo (#2B3674) tidak sesuai tema KM | `shared_top_bar.dart:56` | Terapkan accentColor dari parent agar dinamis per role |
| F3 | Tidak ada shortcut ke halaman yang sering diakses | `shared_sidebar.dart` | Tambah menu "Favorit" atau recent pages |

---

### G. Fitur Baru untuk KM

| ID | Fitur | Deskripsi | Sumber |
|----|-------|-----------|--------|
| G1 | **Counter-sign Rapor Digital** | Setelah WK publish rapor, KM tanda tangan digital → rapor terbit ke OT | Fase 6.3 RPB |
| G2 | **Approve Pembayaran Besar** | Pembayaran > threshold (misal Rp 5jt) perlu approval KM | Fase 5.2 RPB |
| G3 | **Dashboard Cetak PDF** | Tombol cetak laporan dashboard ke PDF | Baru |
| G4 | **Export Laporan Excel** | Export laporan akademik & keuangan ke Excel (.xlsx) | Baru |
| G5 | **Grafik Interaktif** | Grafik dengan filter rentang tanggal, toggle pemasukan/pengeluaran | Baru |

---

## Prioritas & Estimasi

| Prioritas | ID | Item | Sprint | Ketergantungan |
|-----------|----|------|--------|----------------|
| **P0 (Critical)** | A1 | Konsistensi nama tabel | 1 hari | - |
| **P0 (Critical)** | A2 | RBAC enforcement worker | 3 hari | Fase 1 RPB |
| **P1 (Tinggi)** | B1.1-B1.3 | Data attendance & ketuntasan real | 2 hari | - |
| **P1 (Tinggi)** | C1.1 | Perbaiki query akademik | 1 hari | A1 |
| **P1 (Tinggi)** | D1 | Perbaiki query keuangan | 1 hari | A1 |
| **P1 (Tinggi)** | B2.3 | Pull-to-refresh semua halaman | 1 hari | - |
| **P2 (Sedang)** | C1.2-C1.4 | Detail kelas + filter | 3 hari | C1.1 |
| **P2 (Sedang)** | D3-D4 | Pengeluaran + filter periode | 2 hari | D1 |
| **P2 (Sedang)** | E1-E2 | Edit/hapus + target lengkap | 2 hari | - |
| **P2 (Sedang)** | B2.1-B2.2 | Grafik dashboard | 3 hari | B1.1-B1.3 |
| **P2 (Sedang)** | F1 | Badge notifikasi | 2 hari | Fase 4 RPB |
| **P3 (Rendah)** | G1 | Counter-sign rapor | 3 hari | Fase 3+6 RPB |
| **P3 (Rendah)** | G3-G4 | Cetak PDF & export Excel | 3 hari | B2.2, D5 |
| **P3 (Rendah)** | B2.4 | Timestamp last-updated | 0.5 hari | - |
| **P3 (Rendah)** | F2-F3 | Tema dinamis + shortcut | 1 hari | - |
| **P4 (Nice-to-have)** | G2 | Approve pembayaran besar | 2 hari | Fase 5 RPB |
| **P4 (Nice-to-have)** | E3 | Notifikasi pengumuman | 2 hari | Fase 4 RPB |
| **P4 (Nice-to-have)** | E4-E7 | Draft, kategori, detail pengumuman | 2 hari | - |
| **P4 (Nice-to-have)** | G5 | Grafik interaktif | 3 hari | B2.2, D5 |
| **P4 (Nice-to-have)** | B1.4 | Isolasi error per stat card | 1 hari | - |

---

## Tabel Baru yang Diperlukan

```sql
-- Target anggaran bulanan (D2, D3)
CREATE TABLE IF NOT EXISTS budget_targets (
    id TEXT PRIMARY KEY,
    bulan INTEGER NOT NULL,
    tahun INTEGER NOT NULL,
    target_amount REAL DEFAULT 0,
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(bulan, tahun)
);
```

## Perubahan Tabel Existing

```sql
-- announcements (E4, E5, E7)
ALTER TABLE announcements ADD COLUMN created_by TEXT;
ALTER TABLE announcements ADD COLUMN category TEXT DEFAULT 'informasi';
ALTER TABLE announcements ADD COLUMN status TEXT DEFAULT 'published';
ALTER TABLE announcements ADD COLUMN scheduled_at DATETIME;
ALTER TABLE announcements ADD COLUMN updated_at DATETIME;
ALTER TABLE announcements ADD COLUMN target_class_id TEXT;
```

---

## Timeline Eksekusi

```
Sprint 1 ─── A1 + A2 + C1.1 + D1 + B2.3   (Critical fixes)
               │
Sprint 2 ─── B1.x + C1.x + D2 + D3 + D4    (Data accuracy)
               │
Sprint 3 ─── B2.x + F1 + E1 + E2            (UX + Notifications)
               │
Sprint 4 ─── C2 (Detail kelas) + D5         (New screens)
               │
Sprint 5 ─── G1 + G3 + G4 + F2             (New features)
               │
Sprint 6 ─── E3-E7 + G2 + G5 + B1.4        (Nice-to-have)
```

**Total:** ~6 sprint (6 minggu) untuk complete overhaul modul KM.

---

## File yang Akan Diubah / Dibuat

| Aksi | File | Keterangan |
|------|------|------------|
| Edit | `headmaster_dashboard_screen.dart` | Data real, grafik, refresh, error handling |
| Edit | `headmaster_academic_report.dart` | Query benar, filter, data akademik |
| Edit | `headmaster_finance_report.dart` | Pengeluaran, target, filter periode, grafik |
| Edit | `headmaster_announcement.dart` | Edit/hapus, target lengkap, detail, draft |
| Edit | `shared_top_bar.dart` | Badge notifikasi, tema dinamis |
| Edit | `shared_sidebar.dart` | Badge notifikasi |
| Edit | `worker-api/src/index.js` | RBAC enforcement |
| Edit | `schema_lengkap_d1.sql` | Tabel + kolom baru |
| Baru | `km_detail_kelas_screen.dart` | Detail kelas: siswa, nilai, absensi, SPP |
| Baru | `km_laporan_keuangan_detail.dart` | Grafik pemasukan/pengeluaran interaktif |
| Baru | `announcement_detail_screen.dart` | Detail pengumuman penuh |
| Baru | `notification_bell_widget.dart` | Widget bell + badge |
