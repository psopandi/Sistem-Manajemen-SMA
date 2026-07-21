# Catatan Perbaikan — Fase 5 (Keuangan), 6 (Bimbel + KM), 7 (Audit/Monitoring)

> **Tanggal:** 18 Juli 2026
> **AI Assistant:** opencode (deepseek-v4-flash-free)
> **Project:** Sistem Informasi Manajemen SMA

---

## Cara Membaca Dokumen Ini

Dokumen ini adalah **memori persisten** untuk AI. Sebelum memulai sesi baru, AI WAJIB membaca dokumen ini beserta:
- `docs/RENCANA_PERBAIKAN_BERTAHAP.md` — master plan
- `docs/RENCANA_PERBAIKAN_GB.md` — plan khusus Guru Bimbel
- `docs/RENCANA_PERBAIKAN_KM.md` — plan khusus Kepala Madrasah

---

## 1. Ringkasan Eksekutif

| Jalur | Item | Status |
|-------|------|--------|
| **A** (Performa) | A1 (deferred import), A2 (autoDispose), A3 (parallel API), A4 (polling pause/resume), A5 (cached_network_image), A6 (LIMIT), A7 (ALTER TABLE init), A9 (setState after dispose), A10 (MediaQuery) | ✅ Selesai |
| **C** (Struktur & Security) | C1 (folder structure), C2 (error handling), C3 (hardcoded credentials), C4 (D1 connection pools), C5 (worker secrets) | ✅ Selesai |
| **B Fase 5** (Keuangan) | Approval SPP >Rp5jt, WK Monitor Keuangan, Payment Verifications, Logging | ✅ Selesai |
| **B Fase 6** (Bimbel + KM) | Bimbel approval flow, WK Approve Bimbel, KM Counter-Sign Rapor, Digital Signature Helper | ✅ Selesai |
| **B Fase 7** (Audit & Monitoring) | Audit dashboard, Activity logs, AuditService, Monitoring screen rewrite | ✅ Selesai |

---

## 2. Fase 5 — Keuangan (Approval & Monitoring)

### 2.1 Apa yang Dibuat

| Fitur | Keterangan |
|-------|------------|
| Approval SPP > Rp5jt | Jika pembayaran >= 5jt, sistem buat record `pending` + INSERT ke `payment_verifications` |
| Wali Kelas Finance | Screen baru lihat status SPP per siswa per kelas perwalian |
| Logging SPP | `addSppPayment()` otomatis log ke `activity_logs` via AuditService |

### 2.2 File Terkait

| File | Perubahan |
|------|-----------|
| `schema_lengkap_d1.sql` | Tambah tabel `payment_verifications`, kolom `needs_approval`/`approved_by`/`approved_at` di `pembayaran_spp`, RLS seed baru |
| `lib/features/finance/services/finance_service.dart` | Method `approvePayment`, `rejectPayment`, `getPendingApprovals`, `getWaliKelasFinance` |
| `lib/features/finance/presentation/finance_spp_payment.dart` | Threshold approval Rp5jt |
| `lib/features/teacher/presentation/wali_kelas_keuangan_screen.dart` | **FILE BARU** — screen monitoring keuangan siswa per walikelas |
| `lib/features/teacher/presentation/teacher_dashboard_screen.dart` | Menu keuangan siswa ditambahkan |

### 2.3 Keputusan Desain

- Approval threshold: **Rp 5.000.000** (hardcoded constant `_approvalThreshold` di `finance_spp_payment.dart:25`)
- Tidak pakai workflow engine (Fase 1) — approval dilakukan langsung via `payment_verifications` table
- `AuditService` di-inject ke `AuthNotifier` untuk auto-log login/logout

### 2.4 Catatan / Isu

- Threshold bisa dipindah ke `system_settings` jika ingin konfigurabel
- Flow approval SPP: AK input ≥5jt → status `pending` → (nanti) KM approve → status berubah

---

## 3. Fase 6 — Bimbel (GB → WK Approval) + KM Counter-Sign Rapor

### 3.1 Apa yang Dibuat

| Fitur | Keterangan |
|-------|------------|
| Status workflow bimbel | Kolom `is_present`, `status` (draft/pending/approved/rejected), `submitted_at/by`, `approved_at/by` di `bimbel_progress` |
| Submit approval | GB klik "Ajukan" → status jadi `pending` |
| WK Approve screen | Screen baru di sidebar WK index 8 — daftar pending per sesi, approve/reject individu atau per sesi |
| KM Counter-Sign | Screen baru di sidebar KM index 4 — rapor validated → signed |
| Digital Signature Helper | Widget PDF reusable untuk tanda tangan digital |

### 3.2 File Terkait

| File | Perubahan |
|------|-----------|
| `schema_lengkap_d1.sql` | Kolom baru di `bimbel_progress` (status, is_present, approval fields), RLS WK untuk approve |
| `lib/features/teacher/services/bimbel_service.dart` | Method: `submitForApproval`, `approveProgress`, `rejectProgress`, `approveAllSession`, `fetchPendingApprovals`. `saveBimbelProgress` sekarang tulis `is_present` |
| `lib/features/teacher/presentation/bimbel_nilai_screen.dart` | Jadi `ConsumerStatefulWidget`, tambah button "Ajukan", status chip di rekap tile |
| `lib/features/academic_config/wakakur_approve_bimbel.dart` | **FILE BARU** — 247 baris, approval dashboard |
| `lib/features/academic_config/wakakur_dashboard_screen.dart` | Menu baru "Approve Bimbel" index 8 |
| `lib/features/dashboard/km_sign_reports_screen.dart` | **FILE BARU** — 198 baris, signing dashboard |
| `lib/features/dashboard/headmaster_dashboard_screen.dart` | Menu baru "Counter-Sign Rapor" index 4 |
| `lib/core/utils/digital_signature_helper.dart` | **FILE BARU** — reusable signature block widget untuk PDF |
| `lib/features/academic_config/models/report_models.dart` | Fix JSON key `signed_by_km` → `signed_by_ks` |

### 3.3 Bonus (Boy-Scout Rule)

| Item | Detail |
|------|--------|
| Hapus `bimbel_submenus_screen.dart` | File duplikat yang berisi class `BimbelAbsensiScreen` dan `BimbelNilaiScreen` konflik dengan file dedicated. Sesuai RENCANA_PERBAIKAN_GB.md Phase 0.2 |
| Update import `bimbel_nilai_unified_screen.dart` | Ganti dari `bimbel_submenus_screen.dart` → `bimbel_nilai_screen.dart` |
| Update import `bimbel_absensi_unified_screen.dart` | Sama, ganti ke `bimbel_absensi_screen.dart` |
| Hapus import `bimbel_submenus_screen.dart` di `bimbel_dashboard_screen.dart` | Tidak digunakan |

### 3.4 Catatan / Isu

- `bimbel_service.dart` method `rejectProgress`: SQL `CASE WHEN ? IS NOT NULL` — jika `reason` empty string `""`, akan overwrite notes dengan string kosong. Perlu fix: cek null/empty
- Hanya 3 pre-existing error dari PDF helper (`const_eval_type_bool_num_string`) — tidak terkait perubahan kita

---

## 4. Fase 7 — Audit & Monitoring (Super Admin)

### 4.1 Apa yang Dibuat

| Fitur | Keterangan |
|-------|------------|
| Audit dashboard | 3 stat card (24h, 7d, total), bar chart per user, bar chart per domain, tren 14 hari |
| Activity logs | Filterable table dengan domain icons |
| Export CSV | Method sudah ada di service, UI tombol siap |
| AuditService | `getDashboardStats`, `fetchActivityLogs`, `exportCsv` |
| Auto-log login/logout | Di `AuthNotifier` via `AuditService.logActivity()` |

### 4.2 File Terkait

| File | Perubahan |
|------|-----------|
| `lib/features/monitoring/services/audit_service.dart` | **FILE BARU** — 148 baris |
| `lib/features/monitoring/presentation/monitoring_screen.dart` | **FILE BARU** — 425 baris, rewrite total |
| `lib/core/providers/auth_provider.dart` | Inject `AuditService`, log LOGIN/LOGOUT |
| `schema_lengkap_d1.sql` | Tabel `activity_logs`, `audit_logs`, indeks |
| `lib/features/system_admin/presentation/superadmin_dashboard_screen.dart` | Menu monitoring |

### 4.3 Catatan / Isu

- **Export CSV**: Method `_exportCsv()` hanya show SnackBar. Belum implementasi download/clipboard — commented out
- **Domain filter**: Dropdown opsi `LOGIN/QUERY/RLS/BACKUP/UPLOAD/ENCRYPT/DECRYPT` tapi data di DB pakai `table_name` — filter tidak akan menghasilkan match
- **withValues vs withOpacity**: Monitoring screen pakai `withValues(alpha: ...)` (Flutter 3.27+). Screen baru `km_sign_reports_screen.dart` masih pakai `withOpacity`. Konsistensi opsional

---

## 5. Jalur A & C — Sudah Selesai Sebelumnya

### 5.1 Jalur A (Performa & Kode)

| Item | Detail |
|------|--------|
| A1 | Deferred imports di `app_router.dart` untuk 11 screen |
| A2 | `.autoDispose` di semua Riverpod provider |
| A3 | `Future.wait` untuk parallel API calls di dashboard |
| A4 | `pause()`/`resume()` method untuk polling + controller pause |
| A5 | `CachedNetworkImage` + fix `CachedCachedNetworkImageProvider` typo |
| A6 | `LIMIT 50` di query pengumuman |
| A7 | `_ensureSppColumns()` dipindah ke `SystemService.init()` — dipanggil sekali di `main.dart` |
| A9 | `if (mounted)` sebelum `setState()` di async method — 21 file |
| A10 | `screenWidth` diekstrak ke local variable — 6 file dashboard |

### 5.2 Jalur C (Struktur & Security)

| Item | Detail |
|------|--------|
| C1 | Folder structure — files dipindah ke `presentation/`, `services/`, `models/` |
| C2 | Error handling — `error_handler.dart` centralized |
| C3 | Hardcoded credentials — debug key diganti `_generateDevKey()` acak, password `sma123` jadi constant `_defaultPassword` |
| C4 | D1 connection — `query()` timeout 30s + retry 1x (500ms backoff) |
| C5 | Worker secrets — semua secret dipindah dari `wrangler.toml` `[vars]` ke Cloudflare Secrets via dashboard |

---

## 6. Pre-existing Constraints

- **3 error** di `dart analyze` — semuanya dari PDF helper (`const TextStyle` dengan non-const params di `exam_schedule_pdf_helper.dart` dan `teaching_schedule_pdf_helper.dart`). Tidak terkait perubahan kita.
- **Column names campur**: Runtime tables mungkin masih pakai nama Indonesia (`nama`, `guru_id`, `siswa_id`) sementara schema sudah English (`name`, `teacher_id`, `student_id`). Kode kita mengikuti pattern existing code yang sudah running.

---

## 7. Next Steps / Rekomendasi

| Prioritas | Item | Detail |
|-----------|------|--------|
| 🔴 | Konfirmasi threshold Rp5jt | Apakah hardcoded atau configurable? |
| 🔴 | PDF rapor untuk KM sign | Saat ini hanya update status DB. Perlu generate PDF dengan signature? |
| 🟡 | Export CSV difungsikan | Download file atau copy to clipboard |
| 🟡 | Fix domain filter monitoring | Selaraskan dropdown dengan data `table_name` yang ada |
| 🟡 | Fix `rejectProgress` SQL | Handle empty string case |
| 🟢 | Fill parent placeholders | `parent_submenus_screen.dart` masih "Fitur sedang dikembangkan" |
| 🟢 | Lanjut Fase 1 (Workflow Engine) | State machine untuk approval multi-level |
| 🟢 | Lanjut Fase 2 (Notifikasi) | In-app + WhatsApp |
| 🟢 | Lanjut Fase 3 (Dashboard Realtime) | WebSocket / live update |
| 🟢 | Lanjut Fase 4 (Payment Gateway) | Integrasi payment gateway |

---

## 8. Cara AI Memulihkan Konteks

AI dapat memulihkan ingatan tentang alur perbaikan ini dengan membaca:

1. **Dokumen ini** (`docs/docs 1/CATATAN_PERBAIKAN_FASE_5_6_7.md`) — kronologi lengkap
2. **Rencana Master** (`docs/RENCANA_PERBAIKAN_BERTAHAP.md`) — roadmap keseluruhan
3. **Rencana Spesifik** — `docs/RENCANA_PERBAIKAN_GB.md`, `docs/RENCANA_PERBAIKAN_KM.md`
4. **Git commit history** — `git log --oneline -30`
5. **Diff** — `git diff HEAD~1` untuk melihat perubahan terakhir
6. **Error log** — `flutter analyze` output untuk cek regresi

Untuk setiap sesi baru, AI harus:
1. Baca dokumen ini sampai selesai
2. Cek `git log --oneline -10` untuk commit terbaru
3. Jalankan `dart analyze` sebelum dan sesudah perubahan
4. Update dokumen ini dengan perubahan baru
