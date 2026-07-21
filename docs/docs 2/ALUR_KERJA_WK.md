# Alur Kerja Wakil Kurikulum (WK)

## Ringkasan
Wakil Kurikulum mengelola seluruh siklus akademik: penjadwalan, ujian, penilaian, rapor, dan kenaikan kelas.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi, role_code = 'WK'
    → GoRouter redirect ke /wakakur
```

## 2. Dashboard Utama
**File:** `lib/features/academic_config/wakakur_dashboard_screen.dart`

Terdiri dari **8 sub-menu**:

| # | Menu | Screen |
|---|------|--------|
| 1 | Master Akademik | `wakakur_master_akademik.dart` |
| 2 | Jadwal Mengajar | `wakakur_jadwal_mengajar.dart` |
| 3 | Jadwal Ujian | `wakakur_jadwal_ujian.dart` |
| 4 | Monitoring Akademik | `wakakur_monitoring_akademik.dart` |
| 5 | Rapor | `wakakur_rapor.dart` |
| 6 | Kenaikan Kelas | `wakakur_kenaikan.dart` |
| 7 | Laporan Bimbel | `wakakur_laporan_bimbel.dart` |

---

## 3. Workflow per Menu

### 3.1 Master Akademik
**Service:** `AcademicService` → `academic_service.dart`
- **Tahun Ajaran**: Create/Read/Update tahun ajaran, set aktif/non-aktif
- **Semester**: Kelola semester (Ganjil/Genap) dalam tahun ajaran
- **Jurusan**: Kelola jurusan/kompetensi keahlian

### 3.2 Jadwal Mengajar
**Service:** `ScheduleService` → `schedule_service.dart`
- Grid jadwal per kelas (baris = jam, kolom = hari)
- Assign guru, mata pelajaran, dan waktu ke kelas
- Validasi bentrok jadwal

### 3.3 Jadwal Ujian
**Service:** `GradingService` → `grading_service.dart`
- Atur jadwal ujian (PAS/UTS/UAS)
- Tentukan ruang, sesi, mata pelajaran, pengawas
- Per tanggal dan sesi tertentu

### 3.4 Monitoring Akademik
**Service:** `GradingService`
- Monitor progress nilai siswa per kelas
- Lihat guru yang belum input nilai
- Deteksi gap kehadiran

### 3.5 Rapor
**Service:** `GradingService`
- **Leger**: Daftar nilai seluruh siswa per kelas
- **Rapor Siswa**: Rapor individu
- **Transkrip**: Riwayat nilai lintas semester

### 3.6 Kenaikan Kelas
**Service:** `PromotionService` → `promotion_service.dart`
- Tentukan kriteria kenaikan (minimal nilai, kehadiran)
- Evaluasi siswa per kelas
- Promosikan ke kelas berikutnya
- Kelola alumni

### 3.7 Laporan Bimbel
**Service:** `BimbelService` (via teacher)
- Ringkasan program bimbel
- Rata-rata nilai
- Kehadiran peserta
- Progress per program

---

## 4. Alur Data
```
Screen → ref.read(academicProvider) → AcademicService.method()
    → D1Service.query(sql, params) → POST /query → Worker → D1
    → Return List<Map> → Convert ke Model → UI
```

Semua service menggunakan `D1Service` singleton yang mengirim HTTP ke Cloudflare Worker.
