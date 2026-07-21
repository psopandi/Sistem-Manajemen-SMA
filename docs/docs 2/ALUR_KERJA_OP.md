# Alur Kerja Operator (OP)

## Ringkasan
Operator bertanggung jawab atas **input dan pengelolaan data master** yang menjadi fondasi seluruh sistem.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi, role_code = 'OP'
    → GoRouter redirect ke /operator
```

## 2. Dashboard Utama
**File:** `lib/features/master_data/operator_dashboard_screen.dart`

Menampilkan statistik: **Total Siswa, Total Guru, Total Kelas**. Terdiri dari **10 menu input master**:

| # | Menu | Screen |
|---|------|--------|
| 1 | Tahun Ajaran | `operator_master_tahun_ajaran.dart` |
| 2 | Jurusan | `operator_master_jurusan.dart` |
| 3 | Guru | `operator_master_guru.dart` |
| 4 | Siswa | `operator_master_siswa.dart` |
| 5 | Kelas | `operator_master_kelas.dart` |
| 6 | Mata Pelajaran | `operator_master_mapel.dart` |
| 7 | Ekstrakurikuler | `operator_master_ekskul.dart` |
| 8 | Bimbel | `operator_master_bimbel.dart` |
| 9 | Peserta Bimbel | `operator_peserta_bimbel.dart` |
| 10 | Peserta Ekskul | `operator_peserta_ekskul.dart` |

---

## 3. Workflow per Menu

### 3.1 Tahun Ajaran
- CRUD tahun ajaran
- Set status aktif/non-aktif
- **Tabel:** `academic_years`

### 3.2 Jurusan
- CRUD jurusan/kompetensi keahlian
- **Tabel:** `departments`

### 3.3 Guru
- CRUD data guru (NIP, nama, mapel, dll)
- **Auto-create akun login**: INSERT ke `users` + `user_roles` (role GM)
- Password default = NIP
- **Tabel:** `teachers`, `users`, `user_roles`

### 3.4 Siswa
- CRUD data siswa (NIS, nama, kelas, dll)
- **Import Excel**: Upload file → parse → insert batch
- **Export Excel**: Download template / data
- **Auto-create akun orang tua**: INSERT ke `users` + `user_roles` (role OT)
- Password default = NIS
- **Tabel:** `students`, `users`, `user_roles`, `parents`

### 3.5 Kelas
- CRUD kelas
- Assign wali kelas (guru) ke kelas
- **Tabel:** `classes`

### 3.6 Mata Pelajaran
- CRUD mata pelajaran
- Set KKM (Kriteria Ketuntasan Minimal) per mapel
- **Tabel:** `subjects`

### 3.7 Ekstrakurikuler
- CRUD program ekskul
- **Tabel:** `extracurriculars`

### 3.8 Bimbel
- CRUD program bimbingan belajar
- **Tabel:** `bimbel_programs`

### 3.9 Peserta Bimbel
- Daftarkan siswa ke program bimbel
- **Tabel:** `bimbel_participants`

### 3.10 Peserta Ekskul
- Daftarkan siswa ke program ekskul
- **Tabel:** `ekskul_participants`

---

## 4. Service Layer
**File:** `lib/features/master_data/services/master_service.dart`

Satu service menangani **semua 8 entitas master** dengan pola metode seragam:
```
Future<List<dynamic>> getAll<Entity>(...)
Future<void> create<Entity>(...)
Future<void> update<Entity>(...)
Future<void> delete<Entity>(...)
Future<void> import<Entity>Excel(...)
Future<void> export<Entity>Excel(...)
```

**Provider:** `master_provider.dart` menyediakan 10 FutureProviders untuk masing-masing data master.

---

## 5. Alur Data
```
Operator Screen → ref.watch(operatorDashboardProvider)
    → MasterService.getAllStudents() / getAllTeachers() / dll
    → D1Service.query(sql) → POST /query → Worker → D1
    → return List<Map> → Map ke model Student/Teacher/dll → UI
```
