# Analisis & Audit Modul Admin Keuangan (AK)

## Informasi Umum

| Item | Detail |
|------|--------|
| **Kode Role** | `AK` |
| **Route** | `/keuangan` |
| **Dashboard** | `admin_finance_dashboard_screen.dart` (393 baris) |
| **Jumlah Halaman** | 6 (Dashboard, SPP, Other Fees, Operasional, Laporan, Tabungan, Konfigurasi) |
| **Service** | 1 file (`finance_service.dart`, 349 baris) |
| **Model** | 1 file (`finance_models.dart`, 183 baris) |
| **Total LOC** | ~2.400 baris |

---

## Ringkasan Temuan

| Kategori | Jumlah | P0 | P1 | P2 |
|----------|--------|----|----|----|
| Keamanan & Data Integrity | 4 | 2 | 1 | 1 |
| Bug & Logic Error | 6 | 3 | 2 | 1 |
| Schema & Tabel | 4 | 2 | 1 | 1 |
| UI/UX & Tema | 6 | 0 | 0 | 6 |
| Best Practice | 5 | 0 | 1 | 4 |
| **TOTAL** | **25** | **7** | **5** | **13** |

---

## Per File

---

### 1. Dashboard (`admin_finance_dashboard_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| AD1 | 172 | P2 | Warna `Color(0xFF2B3674)` (indigo) untuk judul "Posisi Keuangan" — tidak konsisten dengan tema hijau AK | Ganti ke `Color(0xFF1B5E20)` |
| AD2 | 42-43 | P2 | Label menu `Pembayaran dan Lainnya` tidak deskriptif. | Ganti: `Pembayaran SPP & Tagihan` |
| AD3 | 183-197 | P2 | `FinanceReport.netIncome` hanya `totalSppIn + totalOtherFees - totalExpenses` — **tidak termasuk `totalSavings`**. Saldo kas seharusnya = seluruh pemasukan - pengeluaran | Perbaiki `netIncome` di model: `totalSppIn + totalOtherFees + totalSavings - totalExpenses` |
| AD4 | 376-388 | P1 | Data SPP Analysis **hardcoded** (`75% terbayar`, `150 dari 200 siswa`) — tidak diambil dari DB | Ganti dengan query real-time dari DB |
| AD5 | - | P2 | No auto-refresh dashboard | Tambah `Timer.periodic` 60 detik |
| AD6 | 296-333 | P2 | Transaksi terbaru tidak punta pagination (hardcode LIMIT 10 di service, tidak bisa "Lihat Semua") | Tambah infinite scroll atau pagination |

---

### 2. Pembayaran SPP (`finance_spp_payment.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| SP1 | 165 | **P0** | `Color(0xFF2B3674)` — warna indigo pada tab bar SPP | Ganti ke hijau `Color(0xFF2E7D32)` |
| SP2 | 89 | P1 | `_currentSppAmount = 250000` — default hardcoded | Ambil dari `getSppAmount()` di init |
| SP3 | 141-143 | **P0** | `SppRecord` dibuat dengan `id: ''` — lalu `finance_service.dart:33` generate ID baru (`SPP_${timestamp}`). ID di model tidak terpakai, menyebabkan ambiguity | Hapus `id` dari `SppRecord` atau seragamkan logic pembuatan ID |
| SP4 | - | P2 | Tidak ada filter tahun ajaran — semua history ditampilkan tanpa filter tahun | Tambah filter tahun ajaran |
| SP5 | 318 | P2 | `_riwayatSpp` tidak di-filter berdasarkan tahun/bulan — semua record student ditampilkan | Tambah filter period pada query |
| SP6 | 340-351 | P2 | Print receipt via `ReceiptHelper.printReceipt` — tidak ada pengecekan apakah print berhasil | Tambah try-catch + feedback |

---

### 3. Biaya Operasional (`finance_operational_expenses.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| OP1 | 211 | **P0** | `Color(0xFF2B3674)` — indigo | Ganti ke hijau |
| OP2 | 284 | **P0** | **Hard delete** `DELETE FROM pengeluaran_operasional` — langsung hapus permanen tanpa soft delete | Ganti ke `UPDATE SET is_active = 0` |
| OP3 | - | P2 | Tidak ada batasan edit — siapapun bisa edit pengeluaran kapan saja tanpa audit trail | Tambah `updated_at` dan `updated_by` |
| OP4 | - | P2 | Tidak ada fitur lampiran/bukti transaksi | Tambah field `attachment_url` (R2 Storage) |

---

### 4. Tagihan Lainnya (`finance_other_fees.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| OF1 | 190-191 | **P0** | `Color(0xFF2B3674)` — indigo | Ganti ke hijau |
| OF2 | 198 | P1 | Tombol "Tambah Tagihan" warna indigo `#2B3674` | Ganti ke hijau |
| OF3 | 70-177 | P2 | Dialog tambah tagihan terlalu panjang — gabung ke halaman terpisah | Pisah ke screen sendiri `finance_create_fee_screen.dart` |
| OF4 | 63 | P2 | `payOtherFee()` langsung UPDATE status tanpa verifikasi pembayaran | Tambah field `verified_by` untuk double approval |

---

### 5. Laporan Keuangan (`finance_reports.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| FR1 | 46 | **P0** | `Color(0xFF2B3674)` — indigo pada judul | Ganti ke hijau |
| FR2 | 102 | P1 | `Color(0xFF2B3674)` — indigo pada header jurnal | Ganti ke hijau `Color(0xFF1B5E20)` |
| FR3 | - | P2 | Report hanya untuk **current month** — tidak ada filter bulan/tahun | Tambah dropdown periode |
| FR4 | - | P2 | Tidak ada export PDF/Excel untuk laporan | Tambah button export |
| FR5 | 112 | P2 | Periode report: `_report!.month` diisi bulan sekarang, tapi data SUM dari **semua waktu** (tanpa WHERE month/year) | Tambah filter month/year di query SUM |

---

### 6. Tabungan Siswa (`finance_student_savings.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| TS1 | 157 | **P0** | `Color(0xFF2B3674)` — indigo | Ganti ke hijau |
| TS2 | 318 | P1 | **Dead code**: `final settings = context.mounted ? null : null;` — baris tidak berguna, `settings` tidak dipakai | Hapus baris |
| TS3 | - | P2 | Tidak ada fitur bunga tabungan | Tambah field `interest_rate` di konfigurasi |
| TS4 | 112-117 | P2 | Validasi saldo untuk penarikan hanya di client-side — user bisa bypass dengan HTTP request langsung | Pindah validasi ke worker |
| TS5 | - | P2 | Tidak ada limit transaksi harian | Tambah konfigurasi max transaksi per hari |

---

### 7. Konfigurasi Keuangan (`finance_config_screen.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| FC1 | 80 | **P0** | `Color(0xFF2B3674)` — indigo | Ganti ke hijau |
| FC2 | 150 | P1 | `Color(0xFF2B3674)` — indigo pada title section card | Ganti ke hijau |
| FC3 | - | P2 | Konfigurasi SPP ada di 2 tempat: `FinanceConfigScreen` (via `SystemSettings`) dan `finance_service.dart:140` (`getSppAmount` query langsung `system_settings`) | Konsolidasi: hapus duplikasi, semua ambil dari `SystemSettings` provider |
| FC4 | 64 | P1 | Konfigurasi SPP bisa diubah tanpa konfirmasi ulang — risiko salah input nominal | Tambah konfirmasi dialog + validasi range nominal |

---

### 8. Service Layer (`finance_service.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| FS1 | 335-348 | **P0** | `_ensureFinanceColumns()` — mencoba ALTER TABLE 4 tabel **setiap kali dipanggil**. Migrasi kolom `amount` tidak boleh dilakukan di runtime Flutter | Hapus method, migrasi harus di D1 schema |
| FS2 | 285 | **P0** | Hard delete `DELETE FROM pengeluaran_operasional` | Ganti soft delete |
| FS3 | 2, 4 | P2 | **Duplicate import**: `package:flutter/foundation.dart` diimpor 2x | Hapus duplikat |
| FS4 | 44-53 | P1 | Notifikasi via `announcements` dengan target 'orang_tua' — **semua ortu melihat SEMUA notifikasi**, tidak terfilter per siswa | Tambah kolom `target_student_id` di `announcements` atau buat tabel notifikasi terpisah |
| FS5 | 100-103 | P1 | Query SUM tanpa filter tahun/bulan — menghitung ALL TIME | Tambah filter `WHERE strftime('%Y-%m', tanggal_bayar) = ?` |
| FS6 | 44-50 | P2 | `addSppPayment` panggil `_sendPaymentNotification` — jika notifikasi gagal, throw menandakan pembayaran SPP juga gagal (rollback tidak mungkin karena bukan transaksional) | Pisah: pembayaran dan notifikasi sebagai 2 operasi independen |
| FS7 | - | P2 | Tidak ada `transaction_id` unik per pembayaran (nomor kwitansi) | Generate nomor kwitansi format: `KW/SPP/YYYY/MM/XXXXX` |

---

### 9. Model (`finance_models.dart`)

| ID | Baris | Tingkat | Masalah | Perbaikan |
|----|-------|---------|---------|-----------|
| MO1 | 24-33 | P1 | `SppRecord.fromJson()` key campur aduk: `siswa_id`, `student_id`, `bulan`, `month`, `tahun`, `year`, `tanggal_bayar`, `paid_at` — harusnya konsisten `snake_case` | Standarisasi: pilih antara `siswa_id` atau `student_id`, jangan keduanya |
| MO2 | 63-70 | P1 | `Savings.fromJson()` sama: `siswa_id` vs `student_id`, `tanggal` vs `saved_at` | Konsistensi |
| MO3 | 103-111 | P1 | `OtherFee.fromJson()` key campur aduk: `tenggat_waktu` vs `due_date`, `siswa_id` vs `student_id` | Konsistensi |
| MO4 | 129-136 | P1 | `OperationalExpense.fromJson()` key campur aduk: `keterangan` vs `description`, `tanggal` vs `date`, `kategori` vs `category` | Konsistensi |
| MO5 | 180-182 | P2 | `FinanceReport.netIncome` tidak termasuk `totalSavings` | `totalSppIn + totalOtherFees + totalSavings - totalExpenses` |

---

## Isu Schema / Tabel

| ID | Tabel | Masalah | Perbaikan |
|----|-------|---------|-----------|
| SC1 | `pembayaran_spp` | Tidak ada di schema D1 — dibuat via `_ensureFinanceColumns()` atau sudah ada dari luar | Tambah DDL di `schema_lengkap_d1.sql` |
| SC2 | `tabungan` | Tidak ada di schema D1 | Tambah DDL |
| SC3 | `biaya_lainnya` | Tidak ada di schema D1 | Tambah DDL |
| SC4 | `pengeluaran_operasional` | Tidak ada di schema D1 | Tambah DDL |
| SC5 | **Semua** | Tidak ada `is_active` untuk soft delete | Tambah kolom |
| SC6 | **Semua** | Tidak ada `created_at`, `created_by`, `updated_at`, `updated_by` | Tambah kolom audit |

### DDL yang Disarankan

```sql
CREATE TABLE IF NOT EXISTS pembayaran_spp (
    id TEXT PRIMARY KEY,
    siswa_id TEXT NOT NULL,
    bulan TEXT NOT NULL,
    tahun TEXT NOT NULL,
    amount REAL NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'lunas',
    tanggal_bayar DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    keterangan TEXT,
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

CREATE TABLE IF NOT EXISTS tabungan (
    id TEXT PRIMARY KEY,
    siswa_id TEXT NOT NULL,
    amount REAL NOT NULL,
    saldo_sebelum REAL DEFAULT 0,
    saldo_sesudah REAL DEFAULT 0,
    tanggal DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    jenis TEXT NOT NULL CHECK (jenis IN ('setor', 'tarik')),
    keterangan TEXT,
    created_by TEXT,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

CREATE TABLE IF NOT EXISTS biaya_lainnya (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    amount REAL NOT NULL,
    siswa_id TEXT,
    tenggat_waktu DATETIME,
    status TEXT NOT NULL DEFAULT 'belum',
    paid_at DATETIME,
    verified_by TEXT,
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

CREATE TABLE IF NOT EXISTS pengeluaran_operasional (
    id TEXT PRIMARY KEY,
    keterangan TEXT NOT NULL,
    amount REAL NOT NULL,
    tanggal DATETIME NOT NULL,
    kategori TEXT NOT NULL,
    is_active INTEGER DEFAULT 1,
    lampiran TEXT,
    created_by TEXT,
    updated_at DATETIME,
    FOREIGN KEY (created_by) REFERENCES users(id)
);
```

---

## Ringkasan Tema (Warna)

| Halaman | Warna Salah (Indigo) | Baris | Warna Benar (Hijau) |
|---------|---------------------|-------|---------------------|
| Dashboard | `#2B3674` (judul) | 172 | `#1B5E20` |
| SPP Payment | `#2B3674` (tab bar, title) | 165, 194, 265 | `#2E7D32` |
| SPP Payment | `#2B3674` (tombol Cari) | 221 | `#2E7D32` |
| Operasional | `#2B3674` (judul) | 211 | `#1B5E20` |
| Other Fees | `#2B3674` (judul) | 190 | `#1B5E20` |
| Other Fees | `#2B3674` (tombol Tambah) | 198 | `#2E7D32` |
| Laporan | `#2B3674` (judul) | 46 | `#1B5E20` |
| Laporan | `#2B3674` (header jurnal) | 102 | `#1B5E20` |
| Tabungan | `#2B3674` (judul) | 157 | `#1B5E20` |
| Konfigurasi | `#2B3674` (judul) | 80 | `#1B5E20` |
| Konfigurasi | `#2B3674` (section title) | 150 | `#1B5E20` |

---

## Ringkasan Prioritas

### P0 (Critical — harus diperbaiki segera)
1. **FS1** — `_ensureFinanceColumns()` runtime ALTER TABLE — HAPUS
2. **FS2** — Hard delete pengeluaran operasional
3. **SP1, OP1, OF1, FR1, TS1, FC1, FC2** — Warna indigo (`#2B3674`) harus hijau
4. **SC1-SC4** — Tabel finance tidak ada di schema D1
5. **SP3** — `SppRecord.id = ''` — ID generation tidak konsisten
6. **MO1-MO4** — Key JSON campur aduk
7. **AD4** — Data SPP dashboard hardcoded

### P1 (High)
1. **FR5** — Query SUM tanpa filter periode
2. **FS4** — Notifikasi tidak terfilter per siswa
3. **FS5** — Query SUM all-time
4. **SP2** — Nominal SPP default hardcoded
5. **OF2** — Warna tombol tidak konsisten

### P2 (Medium)
1. **AD3** — `netIncome` tidak termasuk savings
2. **TS2** — Dead code
3. **FC3** — Duplikasi konfigurasi SPP
4. **MO5** — `netIncome` formula salah
5. **FS6** — Notifikasi dan pembayaran tidak terpisah
6. Semua masalah UI/UX lainnya
