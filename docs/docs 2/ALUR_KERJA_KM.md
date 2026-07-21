# Alur Kerja Kepala Madrasah (KM)

## Ringkasan
Kepala Madrasah adalah role dengan akses **view-only / monitoring** untuk mengawasi seluruh aspek madrasah secara makro.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi, role_code = 'KM'
    → GoRouter redirect ke /kepala-madrasah
```

## 2. Dashboard Utama
**File:** `lib/features/dashboard/headmaster_dashboard_screen.dart`

Terdiri dari **4 sub-menu**:

| # | Menu | Screen |
|---|------|--------|
| 0 | Dashboard Utama | `_buildMainContent()` |
| 1 | Laporan Akademik | `headmaster_academic_report.dart` |
| 2 | Laporan Keuangan | `headmaster_finance_report.dart` |
| 3 | Pengumuman | `headmaster_announcement.dart` |

---

## 3. Workflow per Menu

### 3.1 Dashboard Utama (Ringkasan Eksekutif)
- **Ringkasan Eksekutif** dengan 4 kartu statistik:
  - **Siswa Aktif**: `SELECT COUNT(*) FROM students`
  - **Kehadiran**: (belum implementasi penuh — default 0%)
  - **Ketuntasan**: (belum implementasi penuh — default 0%)
  - **Pemasukan**: `SELECT SUM(amount) FROM pembayaran_spp WHERE paid_at LIKE 'YYYY-MM%'`
- Data di-load di `initState()` via `_fetchExecutiveSummary()`
- Menggunakan `D1Service.query()` langsung (tanpa service layer)

### 3.2 Laporan Akademik
**File:** `headmaster_academic_report.dart`
- Lihat ringkasan akademik (nilai, ketuntasan, kehadiran per kelas)
- View-only — tidak ada input/edit

### 3.3 Laporan Keuangan
**File:** `headmaster_finance_report.dart`
- Lihat ringkasan pemasukan dan pengeluaran
- Total penerimaan SPP, biaya operasional, dll
- View-only

### 3.4 Pengumuman
**File:** `headmaster_announcement.dart`
- Buat dan kirim pengumuman ke seluruh wali murid
- Tersimpan di tabel `announcements`

---

## 4. Komponen Bersama
- **SharedSidebar**: Navigasi menu dengan logo sekolah dari `system_settings`
- **SharedTopBar**: Menampilkan nama user, badge role, tombol logout
- **AI Assistant** & **Quran Digital**: Akses dari top bar

---

## 5. Akses Terbatas
Kepala Madrasah **tidak bisa**:
- Mengubah data master
- Mengelola user
- Mengakses konfigurasi sistem
- Backup database
