# Analisis Performa — Sistem Informasi SMA

> **Tanggal:** 17 Juli 2026
> **Tujuan:** Mengidentifikasi penyebab berat/lambatnya aplikasi saat dijalankan & dioperasikan

---

## 1. Bundle Size

| File | Ukuran | Keterangan |
|------|--------|------------|
| `main.dart.js` | **4.63 MB** | Semua screen di-load sekaligus (no code splitting) |
| `canvaskit.wasm` | **6.8 MB** | Render engine Flutter Web (canvaskit) |
| `canvaskit.wasm` (duplicate) | **5.5 MB** | Duplikat tidak normal |
| `skwasm.wasm` | **3.3 MB** | Support library |
| **Total `build/web/`** | **25.76 MB** | Terlalu besar untuk initial load |

---

## 2. Temuan Prioritas

### 🔴 P0 — Critical (Dampak Langsung ke Load Time)

#### 2.1 No Code Splitting
- **Lokasi:** `lib/core/router/app_router.dart:1-24`
- **Masalah:** 15+ screen (login, SA, KS, WK, OP, AK, GM, GB, OT, Quran, AI, dll) di-import **eagerly** dengan `import` biasa.
- **Dampak:** User mengunduh 4.6 MB JS sebelum bisa melihat halaman pertama.
- **Solusi:** Gunakan `deferred as` untuk role-specific screens.

#### 2.2 No Image Caching
- **Lokasi:** 8 tempat (`shared_sidebar.dart:40`, `shared_top_bar.dart:103`, login_screen, teacher & parent dashboard)
- **Masalah:** `Image.network` / `NetworkImage` tanpa cache. Gambar di-download ulang setiap rebuild.
- **Dampak:** Foto profil & logo sekolah re-download tiap ganti halaman.
- **Solusi:** Tambah `cached_network_image` di `pubspec.yaml`, ganti semua `Image.network`.

---

### 🟠 P1 — High (Memperlambat Navigasi & Operasi)

#### 2.3 Sequential API Calls
- **Lokasi:** `teacher_dashboard_screen.dart:70-84`, `headmaster_dashboard_screen.dart:47-59`, `parent_dashboard_screen.dart:49-62`
- **Masalah:** Setiap dashboard membuat 2-3 request HTTP **berurutan** (sequential), padahal bisa paralel.
- **Dampak:** Tambahan ~1-2 detik waktu muat dashboard.
- **Solusi:** Gunakan `Future.wait` untuk request independen.

#### 2.4 Persistent Polling
| Timer | Interval | File |
|-------|----------|------|
| Announcement | 30 detik | `announcement_service.dart:22` |
| Operator stats | 60 detik | `operator_dashboard_screen.dart:56` |
| Wakakur monitoring | 30 detik | `wakakur_monitoring_akademik.dart:27` |

- **Masalah:** Timer berjalan terus meskipun screen tidak aktif.
- **Dampak:** ~2-3 request/menit percuma, boros kuota Worker D1.
- **Solusi:** Hentikan polling saat screen tidak terlihat (`WidgetsBindingObserver`).

#### 2.5 Provider Tidak Pernah Dibersihkan
- **Lokasi:** Semua file di `lib/core/providers/` (master_provider, academic_provider, system_provider, promotion_provider)
- **Masalah:** **0 dari 20+ provider** menggunakan `.autoDispose`. Tidak ada cache TTL.
- **Dampak:** Data master (siswa, guru, kelas, mapel) di-refetch setiap navigasi. Memory bocor.
- **Solusi:** Tambah `.autoDispose` ke semua provider + `keepAlive` dengan TTL 5 menit.

---

### 🟡 P2 — Medium (Degradasi Scrolling & Rebuild)

#### 2.6 `MediaQuery.of(context)` di Build Method
- **Lokasi:** 15+ pemanggilan di semua dashboard
- **Masalah:** `MediaQuery.of(context)` dipanggil di dalam item builder grid (`_buildMenuIcon`).
- **Dampak:** Layout recomputed setiap frame untuk setiap item grid.
- **Solusi:** Ekstrak ke variabel di awal build method.

#### 2.7 `GridView` + `shrinkWrap: true` Anti-pattern
- **Lokasi:** Semua dashboard (7+ dashboard)
- **Masalah:** `shrinkWrap: true` + `NeverScrollableScrollPhysics` + `SingleChildScrollView` — grid tidak bisa virtualize.
- **Dampak:** Semua child di-render sekaligus. Janky kalau item > 20.
- **Solusi:** Ganti ke `SliverGrid` + `CustomScrollView`.

#### 2.8 Excessive `setState` Full Rebuilds
- **Lokasi:** Semua screen files (100+ `setState` calls)
- **Masalah:** Partial update (misal badge count) menyebabkan rebuild seluruh widget tree.
- **Dampak:** Waste CPU, janky animation.
- **Solusi:** Gunakan Riverpod `ref.watch` granular + sub-components.

#### 2.9 `Consumer` Wrapping Large Trees
- **Lokasi:** `operator_master_bimbel.dart:30`, 6 file lainnya
- **Masalah:** `Consumer` membungkus widget tree besar. Polling announcement rebuild seluruh sidebar.
- **Dampak:** Rebuild tidak efisien.
- **Solusi:** Pindahkan `Consumer` ke widget spesifik yang membutuhkan.

#### 2.10 Provider Cascade Rebuilds
- **Lokasi:** `shared_sidebar.dart:23-25`, `shared_top_bar.dart:26-27`
- **Masalah:** Sidebar dan TopBar me-watch `systemSettingsProvider` dan announcement provider. Setiap poll announcement → sidebar rebuild.
- **Dampak:** Rebuild tidak perlu.
- **Solusi:** Pisahkan announcement watch ke sub-widget terpisah.

---

### 🔵 P3 — Low (Future-Proofing)

#### 2.11 Direct SQL di Screen Code
- **Lokasi:** `headmaster_dashboard_screen.dart:47,54`, `headmaster_academic_report.dart:34,44,47`, `headmaster_finance_report.dart:35,49`
- **Masalah:** SQL query langsung dari UI code.
- **Dampak:** Sulit caching, error handling, testing.
- **Solusi:** Pindahkan ke service class.

#### 2.12 SystemSettings Di-fetch Saat Startup
- **Lokasi:** `lib/app.dart:14`
- **Masalah:** `ref.watch(systemSettingsProvider)` trigger network request sebelum screen pertama render.
- **Dampak:** Tambahan latency ke initial load.
- **Solusi:** Buat lazy fetch.

#### 2.13 PDF Generation Block UI Thread
- **Lokasi:** `exam_schedule_pdf_helper.dart`, `teaching_schedule_pdf_helper.dart`, `receipt_helper.dart`
- **Masalah:** PDF generation synchronous dan CPU-intensive.
- **Dampak:** UI freeze saat generate PDF besar.
- **Solusi:** Gunakan `compute()` (isolate) untuk PDF generation.

---

## 3. Prioritas Perbaikan

| # | Perbaikan | Estimasi | Dampak |
|---|-----------|----------|--------|
| 1 | **Deferred imports** di router | 30 menit | ✅ Load time turun 60-70% |
| 2 | **Parallel API calls** (`Future.wait`) | 15 menit | ✅ Dashboard load 1-2s lebih cepat |
| 3 | **Hentikan polling** saat screen inactive | 15 menit | ✅ Hemat request Worker D1 |
| 4 | **`autoDispose` + TTL** di provider | 30 menit | ✅ Memory turun, cache efisien |
| 5 | **`cached_network_image`** | 10 menit | ✅ Gambar tidak re-download |
| 6 | **Ekstrak `MediaQuery`** + kecilkan `Consumer` | 20 menit | ✅ Rebuild lebih ringan |
| 7 | **Ganti `GridView` shrinkWrap → `SliverGrid`** | 30 menit | ✅ Scroll lebih halus |
| 8 | **PDF di isolate** | 15 menit | ✅ Tidak freeze UI |
| 9 | **Refactor `setState` → Riverpod granular** | 2-3 jam | ✅ Rebuild presisi |

---

## 4. Paket Tambahan yang Diperlukan

```yaml
dependencies:
  cached_network_image: ^3.4.0   # cache gambar
  connectivity_plus: ^6.0.0      # deteksi offline
```

## 5. Catatan

- `build/web/main.dart.js` saat ini **4.63 MB**. Target setelah optimasi: **< 2 MB** (dengan deferred imports).
- Duplikasi `canvaskit.wasm` (6.8 MB + 5.5 MB) perlu investigasi apakah bug Flutter version atau konfigurasi.
- Alternatif: coba build dengan `--web-renderer html` untuk bundle lebih kecil (tapi rendering berbeda).
