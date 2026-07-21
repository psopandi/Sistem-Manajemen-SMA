# AUDIT KESIAPAN MODUL — 16 Juli 2026

| Role | % Siap | Layar | Masalah Kritis |
|------|:------:|:-----:|:---|
| **AK** (Admin Keuangan) | ~95% | 7 | 1 stat mock di dashboard (`75% Terbayar` hardcoded) |
| **OT** (Orang Tua) | ~95% | 12+ | 2 file placeholder mati (tidak pernah dinavigasi) |
| **OP** (Operator) | ~85% | 11 | Import `package:sistem_informasi_ma/` — valid, bukan error |
| **KM** (Kepala Madrasah) | ~75% | 4 | Dashboard 2/4 stat mock; Detail button empty; pakai tabel nama Indonesia (`guru`,`siswa`) vs Inggris |
| **SA** (Super Admin) | ~70% | 9 | Double AppBar di `db_diagnostic_screen.dart`; sintaks PostgreSQL `ON CONFLICT` di D1; dashboard 6/8 widget mock |
| **WK** (Waka Kurikulum) | ~65% | 8 | **CRITICAL**: `ScheduleRow.fromJson` field mismatch → jadwal tidak bisa dibaca balik; Generate Rapor & Kirim Pengingat = mock |
| **GB** (Guru Bimbel) | ~60% | 9 | **CRITICAL**: `_participants[index]['siswa']['id']` → runtime crash (data flat, bukan nested); 4 stat hardcoded |
| **GM** (Guru Mapel/Wali) | ~50% | 11 | **CRITICAL**: absensi & nilai simpan hanya `Future.delayed` (tidak ke D1); schedule selection selalu jadwal pertama |

**Rata-rata kesiapan: ~74%**

### Prioritas perbaikan:
1. **GM** — Implementasi save absensi & nilai ke D1 (2 screen)
2. **GB** — Fix `_participants[index]['siswa']` → `['student_id']` di bimbel_submenus_screen.dart
3. **WK** — Fix `ScheduleRow.fromJson` column names di scheduling_models.dart
4. **SA** — Fix double AppBar di db_diagnostic_screen.dart
5. **WK** — Implementasi Generate Rapor sungguhan di wakakur_rapor.dart

### Build status: ✅ Sukses (flutter build web --release)
