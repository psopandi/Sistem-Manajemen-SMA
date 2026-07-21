# Alur Kerja Guru Mapel (GM) & Wali Kelas

## Ringkasan
Guru Mapel mengelola kegiatan belajar-mengajar: jadwal, nilai, absensi, materi, dan ujian. Jika ditetapkan sebagai **Wali Kelas**, mendapat akses tambahan untuk rekap dan data siswa.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi, role_code = 'GM'
    → Cek is_wali_kelas di tabel teachers
    → GoRouter redirect:
        - is_wali_kelas = true  → /guru/wali-kelas
        - is_wali_kelas = false → /guru
```

## 2. Dashboard Guru Mapel (Non Wali Kelas)
**File:** `lib/features/teacher/teacher_dashboard_screen.dart`

| # | Menu | Screen |
|---|------|--------|
| 1 | Jadwal Mengajar | `teacher_jadwal_widget.dart` |
| 2 | Nilai Siswa | `teacher_nilai_screen.dart` |
| 3 | Absensi | `teacher_absensi_screen.dart` |
| 4 | Materi | `teacher_materi_unified_screen.dart` |
| 5 | Exam Proctoring | `teacher_exam_proctoring_screen.dart` |

---

## 3. Workflow per Menu (Guru Mapel)

### 3.1 Jadwal Mengajar
**File:** `teacher_jadwal_widget.dart`
- Lihat jadwal mengajar hari ini & mingguan
- Data dari tabel `jadwal_pelajaran` join `subjects`, `classes`

### 3.2 Nilai Siswa
**File:** `teacher_nilai_screen.dart`
- Input nilai per mata pelajaran
- Per kelas & per jenis penilaian (tugas, UTS, UAS, praktek)
- Otomatis hitung rata-rata
- **Tabel:** `nilai_siswa`

**Alur:**
```
Pilih Kelas → Pilih Jenis Nilai → Input nilai per siswa
    → D1Service.query("INSERT/UPDATE nilai_siswa ...")
    → Hitung rata-rata kelas → Tampilkan
```

### 3.3 Absensi
**File:** `teacher_absensi_screen.dart`
- Presensi kehadiran siswa per pertemuan
- Status: Hadir, Sakit, Izin, Alfa
- **Tabel:** `absensi`

### 3.4 Materi Pembelajaran
**File:** `teacher_materi_unified_screen.dart`
- Upload materi ajar (file) ke **Cloudflare R2**
- Lihat & kelola materi per pertemuan
- **Alur:** Pilih file → `D1Service.uploadFile(bytes, fileName)` → `POST /upload` → Worker simpan ke R2 → return URL

### 3.5 Exam Proctoring
**File:** `teacher_exam_proctoring_screen.dart`
- Pengawasan ujian
- Lihat jadwal ujian yang diawasi
- Konfirmasi kehadiran peserta ujian

---

## 4. Dashboard Wali Kelas
Jika `is_wali_kelas = true`, mendapat **2 menu tambahan**:

| # | Menu | Screen |
|---|------|--------|
| 6 | Rekap Kelas | `wali_kelas_rekap_screen.dart` |
| 7 | Data Siswa | `wali_kelas_data_siswa_screen.dart` |

### 4.1 Rekap Kelas
**File:** `wali_kelas_rekap_screen.dart`
**Service:** `WaliKelasService` → `wali_kelas_service.dart`
- Rekap nilai seluruh mapel di kelas
- Rekap kehadiran
- Cetak laporan

### 4.2 Data Siswa
**File:** `wali_kelas_data_siswa_screen.dart`
- Lihat data profil siswa di kelas binaan
- Informasi kontak orang tua

---

## 5. Guru Bimbel (GB)
Role GB memiliki dashboard terpisah via `bimbel_dashboard_screen.dart`:

| # | Menu |
|---|------|
| 1 | Jadwal Bimbel |
| 2 | Absensi Bimbel |
| 3 | Nilai Bimbel |
| 4 | Materi Bimbel |
| 5 | Latihan Soal |

**Service:** `BimbelService` → `bimbel_service.dart`

---

## 6. Alur Data Umum
```
Screen → TeacherService/WaliKelasService/BimbelService
    → D1Service.query(sql, params)
    → POST /query → Worker → D1
    → List<Map> → Map ke model (TeachingSchedule, dll) → UI
```

Untuk upload materi:
```
Screen → D1Service.uploadFile(bytes, fileName)
    → POST /upload → Worker simpan ke R2 bucket STORAGE
    → return { fileKey, fileName, fileUrl }
    → Simpan URL ke tabel materi
```
