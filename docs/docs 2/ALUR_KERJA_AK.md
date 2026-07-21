# Alur Kerja Admin Keuangan (AK)

## Ringkasan
Admin Keuangan mengelola seluruh transaksi keuangan madrasah: pembayaran SPP, biaya operasional, biaya lain-lain, dan laporan keuangan.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi, role_code = 'AK'
    → GoRouter redirect ke /keuangan
```

## 2. Dashboard Utama
**File:** `lib/features/finance/admin_finance_dashboard_screen.dart`

Terdiri dari **4 menu utama**:

| # | Menu | Screen |
|---|------|--------|
| 1 | Pembayaran SPP | `finance_spp_payment.dart` |
| 2 | Biaya Operasional | `finance_operational_expenses.dart` |
| 3 | Biaya Lain-lain | `finance_other_fees.dart` |
| 4 | Laporan Keuangan | `finance_reports.dart` |

---

## 3. Workflow per Menu

### 3.1 Pembayaran SPP
**File:** `finance_spp_payment.dart`
- Catat pembayaran SPP per siswa
- Per bulan & tahun ajaran
- Validasi jumlah bayar
- **Tabel:** `pembayaran_spp`

**Alur:**
```
Cari siswa → Pilih periode (bulan/tahun) → Input jumlah bayar
    → D1Service.query("INSERT INTO pembayaran_spp ...")
    → Update status pembayaran → Konfirmasi
```

### 3.2 Biaya Operasional
**File:** `finance_operational_expenses.dart`
- Catat pengeluaran operasional madrasah
- Kategori, jumlah, tanggal, keterangan
- **Tabel:** `operational_expenses`

### 3.3 Biaya Lain-lain
**File:** `finance_other_fees.dart`
- Kelola biaya non-SPP (daftar ulang, seragam, kegiatan)
- Tetapkan nominal per jenis biaya
- Catat pembayaran dari siswa
- **Tabel:** `other_fees`, `other_fee_payments`

### 3.4 Laporan Keuangan
**File:** `finance_reports.dart`
- Rekap pemasukan SPP per periode
- Rekap pengeluaran operasional
- Neraca keuangan
- Export laporan (PDF/print via `printing` + `pdf` package)

---

## 4. Service Layer
**File:** `lib/features/finance/services/` (multiple service files)

Menggunakan `D1Service.query()` untuk semua operasi CRUD keuangan.

---

## 5. Integrasi dengan Modul Lain
- **Parent Portal**: Orang tua bisa melihat tagihan SPP dan riwayat pembayaran anak
- **Kepala Madrasah**: Melihat laporan keuangan makro (total pemasukan SPP bulan ini)
