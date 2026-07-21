# Alur Kerja Super Admin (SA)

## Ringkasan
Super Admin adalah pengguna dengan akses tertinggi. Bertanggung jawab atas administrasi sistem, konfigurasi, monitoring, dan keamanan aplikasi.

---

## 1. Login
```
LoginScreen → AuthNotifier.signIn() → D1Service.login() → POST /login
    → Worker verifikasi user & password (SHA-256)
    → Ambil role_code = 'SA'
    → GoRouter redirect ke /superadmin
```

## 2. Dashboard Utama
**File:** `lib/features/system_admin/presentation/superadmin_dashboard_screen.dart`

Terdiri dari **8 sub-menu** navigasi via sidebar:

| # | Menu | Screen |
|---|------|--------|
| 1 | System Dashboard | `system_dashboard_screen.dart` |
| 2 | User Management | `user_management_screen.dart` |
| 3 | Role & Access | `role_access_screen.dart` |
| 4 | Monitoring | `monitoring_screen.dart` |
| 5 | Backup | `backup_screen.dart` |
| 6 | AI Integration | `integration_screen.dart` |
| 7 | App Settings | `app_settings_screen.dart` |
| 8 | DB Diagnostic | `db_diagnostic_screen.dart` |

---

## 3. Workflow per Menu

### 3.1 System Dashboard
**File:** `system_dashboard_screen.dart`
- Menampilkan statistik kunci: jumlah siswa, guru, pemasukan, server uptime
- Grafik aktivitas dan grafik kehadiran
- Data diambil via `D1Service.query()` langsung dari Cloudflare D1

### 3.2 User Management
**File:** `user_management_screen.dart`
- **Cari/Filter** user berdasarkan role
- **Tambah User Baru**: isi form → hash password SHA-256 → INSERT ke tabel `users`
- **Edit User**: update data user
- **Hapus User**: DELETE user + hapus relasi `user_roles`
- Semua operasi via `POST /query` ke Worker

### 3.3 Role & Access
**File:** `role_access_screen.dart`
- Mengelola role (SA, KM, WK, OP, AK, GM, GB, OT)
- Menetapkan role ke user via tabel `user_roles`

### 3.4 Monitoring
**File:** `monitoring_screen.dart`
- Log aktivitas sistem
- Metrik performa database

### 3.5 Backup
**File:** `backup_screen.dart`
- **Download backup**: `GET /backup?api_key=...` → download file SQLite
- Digunakan untuk pemulihan data darurat

### 3.6 AI Integration
**File:** `integration_screen.dart`
- Konfigurasi API Key untuk AI Assistant
- Dua persona: "Sahabat Guru" dan "Sahabat Belajar"
- Mendukung engine **OpenAI** (GPT-4o) dan **Gemini** (1.5 Pro)
- API Key disimpan di tabel `system_settings` (base64-encoded)

### 3.7 App Settings
**File:** `app_settings_screen.dart`
- Pengaturan aplikasi: nama sekolah, logo, app name, dll
- Disimpan di tabel `system_settings`

### 3.8 DB Diagnostic
**File:** `db_diagnostic_screen.dart`
- Alat diagnostik database untuk troubleshooting

---

## 4. Alur Data
```
SA Screen → ref.read(d1ServiceProvider) → D1Service.query(sql, params)
    → http.post(/query) → Worker → env.DB.prepare(sql).bind(params).all()
    → Response JSON → Kembali ke Screen → Update UI (setState)
```

Semua screen menggunakan `ConsumerStatefulWidget` dari Riverpod untuk state management.
