# Rencana Perbaikan Modul Admin Keuangan (AK)

## Ringkasan

Modul AK mencakup **7 halaman** (Dashboard, SPP, Other Fees, Operasional, Laporan, Tabungan, Konfigurasi) + 1 service + 1 model file.

**Temuan kritis:** Migrasi skema di runtime (`_ensureFinanceColumns()`), hard delete, warna indigo di 11 lokasi, key JSON campur aduk, dan 4 tabel finance tidak terdefinisi di schema D1.

Dokumen ini merinci **~25 item perbaikan** dalam 4 fase.

---

## Fase 0 — Perbaikan Darurat (P0, 2 hari)

### 0.1 Hapus `_ensureFinanceColumns()` — Migrasi Runtime Berbahaya

**File:** `finance_service.dart:335-348`

**Masalah:** Method ini dijalankan **setiap kali** `addSppPayment`, `addOperationalExpense`, `addSavings`, atau `fetchFinanceReport` dipanggil — mencoba ALTER TABLE 4 tabel.

**Perbaikan:**

```dart
// HAPUS method _ensureFinanceColumns() SELURUHNYA

// Hapus juga semua pemanggilan:
// - finance_service.dart:28   → await _ensureFinanceColumns();
// - finance_service.dart:97   → await _ensureFinanceColumns();
// - finance_service.dart:252  → await _ensureFinanceColumns();
// - finance_service.dart:294  → await _ensureFinanceColumns();
```

**Migrasi skema harus dilakukan SATU KALI di D1 schema, bukan di Flutter runtime.**

### 0.2 Hard Delete → Soft Delete

**File:** `finance_service.dart:283-289`

```dart
// SEBELUM (RUSAK):
Future<void> deleteOperationalExpense(String id) async {
  await _d1Service.query("DELETE FROM pengeluaran_operasional WHERE id = ?", params: [id]);
}

// SESUDAH (BENAR):
Future<void> deleteOperationalExpense(String id) async {
  await _d1Service.query("UPDATE pengeluaran_operasional SET is_active = 0 WHERE id = ?", params: [id]);
}
```

### 0.3 Fix Warna Indigo → Hijau (11 lokasi)

**Pencarian:** Cari semua `Color(0xFF2B3674)` di folder `lib/features/finance/`

**File-file yang perlu diubah:**

| File | Baris | Ganti ke |
|------|-------|----------|
| `admin_finance_dashboard_screen.dart` | 172 | `Color(0xFF1B5E20)` |
| `finance_spp_payment.dart` | 165, 194, 221, 265 | `Color(0xFF2E7D32)` atau `Color(0xFF1B5E20)` |
| `finance_operational_expenses.dart` | 211 | `Color(0xFF1B5E20)` |
| `finance_other_fees.dart` | 190, 198 | `Color(0xFF1B5E20)` |
| `finance_reports.dart` | 46, 102 | `Color(0xFF1B5E20)` |
| `finance_student_savings.dart` | 157 | `Color(0xFF1B5E20)` |
| `finance_config_screen.dart` | 80, 150 | `Color(0xFF1B5E20)` |

**Perintah replaceAll untuk file yang punya banyak instance `#2B3674`:**

```dart
// Di setiap file finance, ganti:
const Color(0xFF2B3674)
// menjadi:
const Color(0xFF1B5E20)
```

### 0.4 Standardisasi Key JSON di Model

**File:** `finance_models.dart`

**Masalah:** Setiap `fromJson()` punya key campuran Indonesia & Inggris.

**Perbaikan — pilih SATU standar (Inggris/snake_case):**

```dart
// SppRecord.fromJson — gunakan key Inggris konsisten:
factory SppRecord.fromJson(Map<String, dynamic> json) => SppRecord(
  id: json['id'],
  studentId: json['student_id'] ?? '',
  studentName: json['student_name'],
  amount: ((json['amount'] ?? 0) as num).toDouble(),
  paidAt: DateTime.parse(json['paid_at'] ?? DateTime.now().toIso8601String()),
  status: json['status'] ?? 'lunas',
  month: json['month'],
  year: json['year'],
);

// Savings.fromJson:
factory Savings.fromJson(Map<String, dynamic> json) => Savings(
  id: json['id'],
  studentId: json['student_id'] ?? '',
  studentName: json['student_name'],
  amount: ((json['amount'] ?? 0) as num).toDouble(),
  savedAt: DateTime.parse(json['saved_at'] ?? DateTime.now().toIso8601String()),
  type: json['type'],
);

// OtherFee.fromJson:
factory OtherFee.fromJson(Map<String, dynamic> json) => OtherFee(
  id: json['id'],
  name: json['name'],
  amount: ((json['amount'] ?? 0) as num).toDouble(),
  studentId: json['student_id'] ?? '',
  studentName: json['student_name'],
  dueDate: DateTime.parse(json['due_date'] ?? DateTime.now().toIso8601String()),
  status: json['status'],
);

// OperationalExpense.fromJson:
factory OperationalExpense.fromJson(Map<String, dynamic> json) => OperationalExpense(
  id: json['id'],
  description: json['description'] ?? '',
  amount: ((json['amount'] ?? 0) as num).toDouble(),
  date: DateTime.parse(json['date'] ?? DateTime.now().toIso8601String()),
  category: json['category'] ?? 'Umum',
);
```

**Update `toJson()` secara konsisten di semua model:**

```dart
// SppRecord.toJson
Map<String, dynamic> toJson() => {
  'id': id,
  'student_id': studentId,
  'student_name': studentName,
  'amount': amount,
  'paid_at': paidAt.toIso8601String(),
  'status': status,
  'month': month,
  'year': year,
};

// Savings.toJson
Map<String, dynamic> toJson() => {
  'id': id,
  'student_id': studentId,
  'student_name': studentName,
  'amount': amount,
  'saved_at': savedAt.toIso8601String(),
  'type': type,
};

// OperationalExpense.toJson
Map<String, dynamic> toJson() => {
  'id': id,
  'description': description,
  'amount': amount,
  'date': date.toIso8601String(),
  'category': category,
};
```

### 0.5 Fix Dashboard SPP Data — Hardcoded → Real Query

**File:** `admin_finance_dashboard_screen.dart:376-388`

```dart
// SEBELUM (HARDCODED):
const Text('75% Terbayar', ...)
Text('150 dari 200 Siswa sudah lunas', ...)

// SESUDAH (AMBIL DARI DB):
// Di _fetchDashboardData(), tambah:
final sppStats = await _financeService.fetchSppStats();
// data: totalSiswa, totalLunas → tampilkan sebagai persentase real
```

Tambah method di `finance_service.dart`:

```dart
Future<Map<String, dynamic>> fetchSppStats() async {
  final totalSiswa = await _d1Service.query(
    "SELECT COUNT(*) as count FROM students WHERE is_active = 1 AND kelas_id IS NOT NULL"
  );
  final totalLunas = await _d1Service.query(
    "SELECT COUNT(DISTINCT siswa_id) as count FROM pembayaran_spp WHERE status = 'lunas' AND strftime('%Y-%m', tanggal_bayar) = strftime('%Y-%m', 'now')"
  );
  final countSiswa = totalSiswa.first['count'] ?? 0;
  final countLunas = totalLunas.first['count'] ?? 0;
  return {
    'totalSiswa': countSiswa,
    'totalLunas': countLunas,
    'persentase': countSiswa > 0 ? countLunas / countSiswa : 0,
  };
}
```

---

## Fase 1 — Schema & DDL (P1-P0, 2 hari)

### 1.1 DDL Tabel Finance — Tambah ke `schema_lengkap_d1.sql`

```sql
-- ==========================================
-- TABEL KEUANGAN (Domain Admin Keuangan)
-- ==========================================

CREATE TABLE IF NOT EXISTS pembayaran_spp (
    id TEXT PRIMARY KEY,
    student_id TEXT NOT NULL,
    month TEXT NOT NULL,
    year TEXT NOT NULL,
    amount REAL NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'lunas',
    paid_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description TEXT,
    receipt_number TEXT,                -- nomor kwitansi: KW/SPP/YYYY/MM/XXXXX
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id) REFERENCES students(id)
);

CREATE TABLE IF NOT EXISTS savings (
    id TEXT PRIMARY KEY,
    student_id TEXT NOT NULL,
    amount REAL NOT NULL,
    balance_before REAL DEFAULT 0,
    balance_after REAL DEFAULT 0,
    saved_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    type TEXT NOT NULL CHECK (type IN ('deposit', 'withdraw')),
    description TEXT,
    created_by TEXT,
    FOREIGN KEY (student_id) REFERENCES students(id)
);

CREATE TABLE IF NOT EXISTS other_fees (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    amount REAL NOT NULL,
    student_id TEXT,
    due_date DATETIME,
    status TEXT NOT NULL DEFAULT 'unpaid',
    paid_at DATETIME,
    verified_by TEXT,
    created_by TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id) REFERENCES students(id)
);

CREATE TABLE IF NOT EXISTS operational_expenses (
    id TEXT PRIMARY KEY,
    description TEXT NOT NULL,
    amount REAL NOT NULL,
    date DATETIME NOT NULL,
    category TEXT NOT NULL,
    is_active INTEGER DEFAULT 1,
    attachment_url TEXT,
    created_by TEXT,
    updated_at DATETIME,
    FOREIGN KEY (created_by) REFERENCES users(id)
);

-- Index untuk performance query keuangan
CREATE INDEX IF NOT EXISTS idx_pembayaran_spp_student ON pembayaran_spp(student_id, year, month);
CREATE INDEX IF NOT EXISTS idx_pembayaran_spp_date ON pembayaran_spp(paid_at);
CREATE INDEX IF NOT EXISTS idx_savings_student ON savings(student_id, saved_at);
CREATE INDEX IF NOT EXISTS idx_other_fees_student ON other_fees(student_id, status);
CREATE INDEX IF NOT EXISTS idx_operational_expenses_date ON operational_expenses(date);
```

### 1.2 Update Query di Service → Pakai Nama Tabel Baru

| Tabel Lama | Tabel Baru | File:Baris |
|------------|------------|------------|
| `pembayaran_spp` | `pembayaran_spp` (tetap, tambah kolom `receipt_number`) | service:13,30,100,123,338,344 |
| `tabungan` | `savings` | service:82,101,126,296,339,345 |
| `biaya_lainnya` | `other_fees` | service:102,165,177,181,223,340 |
| `pengeluaran_operasional` | `operational_expenses` | service:103,129,241,253,269,285,341,346 |

**Catatan:** Jika mau bertahap, bisa pakai nama tabel baru + VIEW untuk backward compatibility:
```sql
CREATE VIEW IF NOT EXISTS pembayaran_spp AS SELECT * FROM pembayaran_spp_new;
```

Namun saran saya: **langsung rename** karena semua query ada di Flutter — lebih mudah di-refactor sekaligus.

### 1.3 Tambah Kolom Audit

```sql
ALTER TABLE pembayaran_spp ADD COLUMN created_by TEXT;
ALTER TABLE pembayaran_spp ADD COLUMN created_at DATETIME DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE savings ADD COLUMN created_by TEXT;

ALTER TABLE other_fees ADD COLUMN verified_by TEXT;
ALTER TABLE other_fees ADD COLUMN created_by TEXT;
ALTER TABLE other_fees ADD COLUMN created_at DATETIME DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE operational_expenses ADD COLUMN is_active INTEGER DEFAULT 1;
ALTER TABLE operational_expenses ADD COLUMN attachment_url TEXT;
ALTER TABLE operational_expenses ADD COLUMN created_by TEXT;
ALTER TABLE operational_expenses ADD COLUMN updated_at DATETIME;
```

---

## Fase 2 — Perbaikan Logic & Query (P1, 3 sprint)

### 2.1 Fix Query SUM — Tambah Filter Periode

**File:** `finance_service.dart:95-117`

```dart
Future<FinanceReport> fetchFinanceReport({String? month, String? year}) async {
  final now = DateTime.now();
  final targetMonth = month ?? now.month.toString().padLeft(2, '0');
  final targetYear = year ?? now.year.toString();
  final datePrefix = '$targetYear-$targetMonth';  --  "YYYY-MM"

  final sppSum = await _d1Service.query(
    "SELECT COALESCE(SUM(amount), 0) as total FROM pembayaran_spp WHERE status = 'lunas' AND strftime('%Y-%m', paid_at) = ?",
    params: [datePrefix]
  );
  // ... filter savings, other_fees, expenses juga dengan periode yang sama
}
```

### 2.2 Fix `netIncome` — Tambah Savings

**File:** `finance_models.dart:180-182`

```dart
double get netIncome => totalSppIn + totalOtherFees + totalSavings - totalExpenses;
```

### 2.3 Fix Notifikasi — Filter Per Siswa

**File:** `finance_service.dart:56-76`

```dart
Future<void> _sendPaymentNotification({
  required String studentId,
  required String title,
  required String content,
}) async {
  try {
    // Dapatkan user_id orang tua dari student
    final parentResult = await _d1Service.query(
      "SELECT u.id FROM users u "
      "JOIN user_roles ur ON u.id = ur.user_id "
      "JOIN students s ON u.id = s.parent_user_id "
      "WHERE s.id = ? AND ur.role_id = 'r8'",
      params: [studentId]
    );

    if (parentResult.isNotEmpty) {
      final parentUserId = parentResult.first['id'];
      final id = "NOTIF_${DateTime.now().millisecondsSinceEpoch}";
      await _d1Service.query("""
        INSERT INTO notifications (id, user_id, title, content, is_read, created_at)
        VALUES (?, ?, ?, ?, 0, ?)
      """, params: [
        id, parentUserId, title, content, DateTime.now().toIso8601String(),
      ]);
    }
  } catch (e) {
    debugPrint("Error sending notification: $e");
    // Jangan throw — notifikasi gagal != transaksi gagal
  }
}
```

**Catatan:** Butuh tabel `notifications` + kolom `parent_user_id` di `students`. Jika tabel `notifications` belum ada, buat:

```sql
CREATE TABLE IF NOT EXISTS notifications (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    title TEXT NOT NULL,
    content TEXT,
    is_read INTEGER DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id)
);
```

### 2.4 Pisah Notifikasi dari Transaksi

**File:** `finance_service.dart:44-53` — `addSppPayment` & `addSavings`

```dart
Future<void> addSppPayment(SppRecord record) async {
  // 1. INSERT pembayaran — ini yang utama
  await _d1Service.query(...);

  // 2. Notifikasi — PISAH, jangan pakai await
  //    Jalankan async tanpa menunggu (fire-and-forget)
  _sendPaymentNotification(
    studentId: record.studentId,
    title: 'Pembayaran SPP Berhasil',
    content: '...',
  ); // tidak perlu await — kegagalan notifikasi tidak menggagalkan pembayaran
}
```

### 2.5 Fix ID Generation

**File:** `finance_service.dart:33` — ID SPP

```dart
// SEBELUM: "SPP_${DateTime.now().millisecondsSinceEpoch}"
// — tidak ada receipt_number

// SESUDAH:
final receiptNumber = 'KW/SPP/$tahun/${bulan.padLeft(2, '0')}/${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
final id = receiptNumber;
```

Atau lebih baik — `id` tetap UUID, tambah field `receipt_number` terpisah.

### 2.6 Sederhanakan `SppRecord`

**File:** `finance_models.dart`

```dart
// Hapus konstruktor id: '' pattern — ID harus di-generate oleh service
// Update SppRecord — id jadi nullable saat create
class SppRecord {
  final String? id;           // null saat baru, diisi service
  final String studentId;
  final String? studentName;
  final double amount;
  final DateTime paidAt;
  final String status;
  final String? month;
  final String? year;

  // CopyWith untuk update
  SppRecord copyWith({...}) => SppRecord(...);
}
```

---

## Fase 3 — UI/UX & Fitur Tambahan (P2, 2 sprint)

### 3.1 Dashboard — Auto-Refresh & Statistik Real

| Item | Detail |
|------|--------|
| **Auto-refresh** | `Timer.periodic(Duration(seconds: 60), _fetchDashboardData)` |
| **SPP Analysis** | Ambil data real dari DB (Fase 0.5) |
| **Grafik tren** | Tambah chart: tren pemasukan SPP per bulan (6 bulan terakhir) |
| **Clickable cards** | Tap stat card → navigasi ke halaman terkait |

### 3.2 SPP Payment — Filter & UX

| Item | Detail |
|------|--------|
| **Filter tahun ajaran** | Dropdown filter tahun ajaran |
| **Pagination history** | Load 12 record per batch, infinite scroll |
| **Batch payment** | Bayar SPP beberapa bulan sekaligus (cicilan) |
| **Export Excel** | Download history SPP per siswa |

### 3.3 Operational Expenses — Lampiran & Validasi

| Item | Detail |
|------|--------|
| **Lampiran foto/PDF** | Upload bukti transaksi ke R2 |
| **Kategori dinamis** | Tambah/edit kategori via konfigurasi |
| **Approval opsional** | Konfig: apakah butuh approval KM untuk > nominal tertentu |

### 3.4 Other Fees — Verifikasi & Target

| Item | Detail |
|------|--------|
| **Verified by** | Field `verified_by` untuk lacak siapa yang verifikasi pembayaran |
| **Target by kelas** | Target tagihan per kelas spesifik (tidak hanya grade level) |
| **Reminder** | Kirim notifikasi otomatis H-7 sebelum tenggat |

### 3.5 Reports — Filter & Export

| Item | Detail |
|------|--------|
| **Filter period** | Dropdown bulan + tahun |
| **Export PDF** | Generate PDF laporan keuangan |
| **Export Excel** | Download rekap dalam format Excel |
| **Grafik** | Pie chart pemasukan vs pengeluaran |

### 3.6 Savings — Bunga & Limit

| Item | Detail |
|------|--------|
| **Bunga tabungan** | Field `interest_rate` di konfigurasi (opsional) |
| **Limit harian** | Max penarikan per hari (konfigurable) |
| **Buku tabungan PDF** | Cetak buku tabungan PDF (existing via ReceiptHelper) |

### 3.7 Konfigurasi — Konsolidasi

| Item | Detail |
|------|--------|
| **Hapus duplikasi SPP config** | `finance_service.dart:140-161` query langsung `system_settings` → ganti pakai `SystemSettings` provider |
| **Konfirmasi simpan** | Dialog konfirmasi + validasi range nominal (min/max) |

---

## Ringkasan Timeline

```
Fase 0 (P0 — Darurat) ─────────────── 2 hari
  │  0.1 Hapus _ensureFinanceColumns()
  │  0.2 Hard delete → soft delete
  │  0.3 Fix warna indigo → hijau (11 lokasi)
  │  0.4 Standardisasi key JSON model
  │  0.5 Fix dashboard SPP hardcoded
  │
Fase 1 (P0-P1 — Schema & DDL) ─────── 2 hari
  │  1.1 DDL 4 tabel finance + index
  │  1.2 Update query service ke tabel baru
  │  1.3 Tambah kolom audit
  │
Fase 2.1-2.3 (P1 — Logic Fix) ─────── 2 sprint (4 hari)
  │  2.1 Fix query SUM filter periode
  │  2.2 Fix netIncome formula
  │  2.3 Fix notifikasi filter per siswa
  │
Fase 2.4-2.6 (P1 — Service Fix) ───── 1 sprint (2 hari)
  │  2.4 Pisah notifikasi dari transaksi
  │  2.5 Fix ID generation
  │  2.6 Simplify SppRecord model
  │
Fase 3.1-3.4 (P2 — UI/UX) ─────────── 2 sprint (4 hari)
  │  Dashboard, SPP, Operasional, Other Fees
  │
Fase 3.5-3.7 (P2 — Fitur Tambahan) ── 2 sprint (4 hari)
  │  Reports, Savings, Konfigurasi
```

**Total:** ~18 hari efektif (4 minggu)

---

## Daftar File yang Diubah

| Aksi | File | Fase |
|------|------|------|
| Edit | `admin_finance_dashboard_screen.dart` | 0, 3 |
| Edit | `finance_spp_payment.dart` | 0, 2, 3 |
| Edit | `finance_operational_expenses.dart` | 0, 3 |
| Edit | `finance_other_fees.dart` | 0, 3 |
| Edit | `finance_reports.dart` | 0, 3 |
| Edit | `finance_student_savings.dart` | 0, 2, 3 |
| Edit | `finance_config_screen.dart` | 0, 3 |
| Edit | `services/finance_service.dart` | 0, 1, 2 |
| Edit | `models/finance_models.dart` | 0, 2 |
| Edit | `schema_lengkap_d1.sql` | 1 |
| Baru | — | — |

**Total:** 10 file edit = **10 file affected**
