# Analisis Alur Kerja Sistem Informasi Madrasah

## Ringkasan Proyek
- **Nama:** Sistem Informasi Madrasah (SIM)
- **Platform:** Flutter Multi-Platform (Android, iOS, Web, Windows, macOS, Linux)
- **Backend:** Cloudflare Workers + D1 (SQLite) + R2 Storage
- **State Management:** Riverpod (flutter_riverpod)
- **Routing:** go_router
- **Database:** Cloudflare D1 (SQLite via HTTP API)

---

## Arsitektur Sistem

```
[Flutter App] --HTTP--> [Cloudflare Worker API] --SQL--> [Cloudflare D1 (SQLite)]
                              |
                         [R2 Storage] (file upload)
```

### Endpoint Worker (`worker-api/src/index.js`)

| Method | Endpoint | Fungsi |
|--------|----------|--------|
| POST | `/login` | Login + validasi device (max 2) + ambil roles |
| POST | `/query` | Eksekusi SQL aman (DROP/TRUNCATE diblokir) |
| POST | `/upload` | Upload file ke R2 Storage |
| GET | `/file/*` | Proxy akses file dari R2 |
| GET | `/backup` | Download dump database SQLite |
| GET | `/health` | Health check (DB & Storage) |

---

## Alur Login & Navigasi Role

```
LoginScreen → AuthNotifier.signIn() → D1Service.login()
    → POST /login → Worker verifikasi
    → return AppUser { role_code, is_wali_kelas }
    → GoRouter redirect ke dashboard sesuai role
```

### 8 Aktor Pengguna

| # | Kode | Role | Route | Dashboard |
|---|------|------|-------|-----------|
| 1 | SA | Super Admin | `/superadmin` | `superadmin_dashboard_screen.dart` |
| 2 | KM | Kepala Madrasah | `/kepala-madrasah` | `headmaster_dashboard_screen.dart` |
| 3 | WK | Wakil Kurikulum | `/wakakur` | `wakakur_dashboard_screen.dart` |
| 4 | OP | Operator | `/operator` | `operator_dashboard_screen.dart` |
| 5 | AK | Admin Keuangan | `/keuangan` | `admin_finance_dashboard_screen.dart` |
| 6 | GM | Guru Mapel | `/guru` | `teacher_dashboard_screen.dart` |
| 7 | GB | Guru Bimbel | `/bimbel` | `bimbel_dashboard_screen.dart` |
| 8 | OT | Orang Tua | `/orang-tua` | `parent_dashboard_screen.dart` |

> GM dengan `is_wali_kelas = true` diarahkan ke `/guru/wali-kelas`.

---

## Alur Data Umum

```
Screen (ConsumerStatefulWidget)
    → ref.read(d1ServiceProvider) atau service spesifik
    → D1Service.query(sql, params) atau D1Service.login() / uploadFile()
    → http.post(/query atau /login atau /upload)
    → Worker → env.DB.prepare(sql).bind(params).all()
    → Response JSON → return ke screen → setState / rebuild UI
```

---

## Ringkasan Workflow per Role

### Super Admin (SA)
**Fokus:** Administrasi sistem, user management, backup, monitoring, konfigurasi AI
**8 Menu:** System Dashboard, User Management, Role & Access, Monitoring, Backup, AI Integration, App Settings, DB Diagnostic

### Kepala Madrasah (KM)
**Fokus:** Monitoring makro (view-only)
**4 Menu:** Dashboard Utama (statistik), Laporan Akademik, Laporan Keuangan, Pengumuman

### Wakil Kurikulum (WK)
**Fokus:** Siklus akademik penuh
**7 Menu:** Master Akademik, Jadwal Mengajar, Jadwal Ujian, Monitoring Akademik, Rapor, Kenaikan Kelas, Laporan Bimbel

### Operator (OP)
**Fokus:** Input & pengelolaan data master
**10 Menu:** Tahun Ajaran, Jurusan, Guru, Siswa, Kelas, Mapel, Ekskul, Bimbel, Peserta Bimbel, Peserta Ekskul
**Fitur khusus:** Auto-create akun, import/export Excel

### Admin Keuangan (AK)
**Fokus:** Transaksi keuangan
**4 Menu:** Pembayaran SPP, Biaya Operasional, Biaya Lain-lain, Laporan Keuangan

### Guru Mapel (GM)
**Fokus:** KBM (Kegiatan Belajar Mengajar)
**5 Menu + 2 (wali kelas):** Jadwal, Nilai, Absensi, Materi, Exam Proctoring, Rekap Kelas, Data Siswa

### Guru Bimbel (GB)
**Fokus:** Program bimbingan belajar
**5 Menu:** Jadwal Bimbel, Absensi Bimbel, Nilai Bimbel, Materi Bimbel, Latihan Soal

### Orang Tua (OT)
**Fokus:** Monitoring anak (view-only)
**7 Menu:** Akademik, Keuangan, Tabungan, Jadwal, Materi, Bimbel, Pengumuman

---

## Shared Tools (Lintas Role)

| Tool | Screen | Fungsi |
|------|--------|--------|
| AI Sahabat Guru | `ai_chat_screen.dart` | Chat AI untuk guru (OpenAI/Gemini) |
| AI Sahabat Belajar | `ai_chat_screen.dart` | Chat AI untuk siswa |
| Al-Qur'an Digital | `quran_screen.dart` | Baca Al-Qur'an online |

---

## State Management

```
main.dart
  └── ProviderScope (Riverpod root)
       └── MyApp (ConsumerWidget)
            └── MaterialApp.router (go_router)
                 ├── authProvider (StateNotifier<AuthState>)
                 ├── systemSettingsProvider (FutureProvider<SystemSettings>)
                 ├── d1ServiceProvider (Provider<D1Service>)
                 ├── academicProvider (Provider gabungan)
                 ├── masterProvider (10 FutureProviders)
                 └── promotionProvider (FutureProvider)
```

## File Struktur

```
lib/
├── main.dart                          # Entry point
├── app.dart                           # MyApp (ConsumerWidget)
├── injection.dart                     # setupInjection()
├── core/
│   ├── constants/app_settings.dart
│   ├── network/
│   │   ├── d1_config.dart             # baseUrl & apiKey
│   │   └── d1_service.dart            # Singleton HTTP client
│   ├── providers/
│   │   ├── auth_provider.dart         # AuthNotifier
│   │   ├── d1_provider.dart
│   │   ├── system_provider.dart
│   │   ├── academic_provider.dart
│   │   ├── master_provider.dart
│   │   └── promotion_provider.dart
│   ├── router/app_router.dart         # GoRouter + role routing
│   ├── mixins/
│   └── utils/
├── features/
│   ├── auth/presentation/login_screen.dart
│   ├── dashboard/                     # Kepala Madrasah
│   ├── academic_config/               # Wakil Kurikulum
│   ├── master_data/                   # Operator
│   ├── finance/                       # Admin Keuangan
│   ├── teacher/                       # Guru Mapel & Guru Bimbel
│   ├── parent/                        # Orang Tua
│   ├── system_admin/                  # Super Admin
│   ├── announcement/                  # Pengumuman
│   └── shared_tools/                  # AI & Quran Digital
└── shared/
    ├── models/
    │   ├── app_user.dart
    │   ├── guru.dart
    │   └── siswa.dart
    ├── services/ai_service.dart
    └── widgets/
        ├── shared_sidebar.dart
        ├── shared_top_bar.dart
        └── profile_settings_screen.dart
```
