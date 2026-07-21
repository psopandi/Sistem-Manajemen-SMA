# Alur Kerja Orang Tua / Parent (OT)

## Ringkasan
Orang Tua/Wali dapat memantau perkembangan akademik, kehadiran, keuangan, dan kegiatan anak mereka secara real-time.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi, role_code = 'OT'
    → GoRouter redirect ke /orang-tua
```

## 2. Dashboard Utama
**File:** `lib/features/parent/parent_dashboard_screen.dart`

Dashboard menampilkan **ringkasan**:
- Profil anak (nama, kelas, foto)
- Kehadiran hari ini
- Tagihan SPP yang belum dibayar
- Saldo tabungan
- Jadwal ujian terdekat
- News feed / pengumuman

---

## 3. Sub-Menu
**File:** `parent_submenus_screen.dart` (navigasi tambahan)

| # | Menu | Screen |
|---|------|--------|
| 1 | Akademik | `parent_akademik_screen.dart` |
| 2 | Keuangan | `parent_keuangan_screen.dart` |
| 3 | Tabungan | `parent_tabungan_screen.dart` |
| 4 | Jadwal | `parent_jadwal_widget.dart` |
| 5 | Materi | `parent_materi_screen.dart` |
| 6 | Bimbel | `parent_bimbel_screen.dart` |
| 7 | Pengumuman | (dari announcement module) |

---

## 4. Workflow per Menu

### 4.1 Akademik
**File:** `parent_akademik_screen.dart`
- Lihat **nilai** semua mata pelajaran anak
- Lihat **rekap kehadiran** (hadir/sakit/izin/alfa)
- Data per semester

**Service:** `ParentService.getChildGrades()`, `ParentService.getChildAttendance()`

### 4.2 Keuangan
**File:** `parent_keuangan_screen.dart`
- Riwayat pembayaran SPP
- Tagihan yang belum dibayar
- Biaya lain-lain
- **View-only** — tidak bisa melakukan pembayaran dari app

**Service:** `ParentService.getChildFinance()`

### 4.3 Tabungan
**File:** `parent_tabungan_screen.dart`
- Lihat saldo tabungan anak
- Riwayat transaksi (setor/tarik)
- **View-only**

**Service:** `ParentService.getChildSavings()`

### 4.4 Jadwal
**File:** `parent_jadwal_widget.dart`
- Jadwal pelajaran mingguan anak
- Per hari & jam

**Service:** `ParentService.getChildSchedule()`

### 4.5 Materi
**File:** `parent_materi_screen.dart`
- Lihat materi pembelajaran yang diunggah guru
- Download/file preview

**Service:** `ParentService.getStudyMaterials()`

### 4.6 Bimbel
**File:** `parent_bimbel_screen.dart`
- Lihat program bimbel yang diikuti anak
- Progress & nilai bimbel
- Jadwal sesi bimbel
- Materi bimbel

**Service:** `ParentService.getBimbelProgress()`

### 4.7 Pengumuman
**File:** `announcement/presentation/parent_announcement_screen.dart`
- Lihat pengumuman dari sekolah (kepala madrasah/guru)
- **Tabel:** `announcements` (filter by target_role)

**Service:** `AnnouncementService`

---

## 5. Service Layer
**File:** `lib/features/parent/services/parent_service.dart`

Mencakup semua metode untuk data anak:
```
getChildProfile(userId) → data siswa
getChildGrades(childId, semesterId) → nilai
getChildAttendance(childId, semesterId) → kehadiran
getChildFinance(childId) → SPP & biaya
getChildSavings(childId) → tabungan
getChildSchedule(childId) → jadwal
getStudyMaterials(childId) → materi
getBimbelProgress(childId) → progress bimbel
```

Semua metode menggunakan `D1Service.query()` ke Cloudflare Worker.

---

## 6. Alur Data
```
Parent Screen → ref.read(d1ServiceProvider) → ParentService.method()
    → D1Service.query(sql, params) → POST /query → Worker → D1
    → return List<Map> → Map ke model → UI
```

---

## 7. Batasan / View-Only
Orang Tua **tidak bisa**:
- Mengubah data apapun
- Melakukan pembayaran
- Mengirim pesan
- Mengakses user lain
