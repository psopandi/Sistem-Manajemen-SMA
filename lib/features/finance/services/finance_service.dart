import '../../../core/network/d1_service.dart';
import 'package:flutter/foundation.dart';
import '../models/finance_models.dart';
import '../../monitoring/services/audit_service.dart';

class FinanceService {
  final _d1Service = D1Service();
  final _auditService = AuditService(D1Service());

  Future<List<SppRecord>> fetchSppByStudent(String studentId) async {
    try {
      final sql = """
        SELECT sr.*, s.name as student_name
        FROM pembayaran_spp sr
        JOIN students s ON sr.siswa_id = s.id
        WHERE sr.siswa_id = ?
        ORDER BY sr.tanggal_bayar DESC
      """;
      final results = await _d1Service.query(sql, params: [studentId]);
      return results.map((e) => SppRecord.fromJson(e)).toList();
    } catch (e) {
      debugPrint("Error fetchSppByStudent: $e");
      return [];
    }
  }

  Future<void> addSppPayment(SppRecord record, {bool needsApproval = false}) async {
    try {
      final id = "SPP_${DateTime.now().millisecondsSinceEpoch}";

      if (needsApproval) {
        await _d1Service.query("""
          INSERT INTO pembayaran_spp (id, siswa_id, bulan, tahun, amount, status, tanggal_bayar, needs_approval)
          VALUES (?, ?, ?, ?, ?, ?, ?, 1)
        """, params: [
          id,
          record.studentId,
          record.month,
          record.year,
          record.amount,
          record.status,
          record.paidAt.toIso8601String()
        ]);

        await _d1Service.query("""
          INSERT INTO payment_verifications (id, payment_id, payment_type, amount, status, requested_by)
          VALUES (?, ?, 'spp', ?, 'pending', ?)
        """, params: [
          "PV_${DateTime.now().millisecondsSinceEpoch}",
          id,
          record.amount,
          record.studentId,
        ]);
      } else {
        await _d1Service.query("""
          INSERT INTO pembayaran_spp (id, siswa_id, bulan, tahun, amount, status, tanggal_bayar)
          VALUES (?, ?, ?, ?, ?, ?, ?)
        """, params: [
          id,
          record.studentId,
          record.month,
          record.year,
          record.amount,
          record.status,
          record.paidAt.toIso8601String()
        ]);
      }

      await _sendPaymentNotification(
        studentId: record.studentId,
        title: needsApproval ? 'Pembayaran SPP Perlu Persetujuan' : 'Pembayaran SPP Berhasil',
        content: needsApproval
            ? 'Pembayaran SPP ${record.month} ${record.year} sebesar Rp ${record.amount.toStringAsFixed(0)} diajukan dan menunggu persetujuan Kepala Sekolah.'
            : 'Pembayaran SPP untuk bulan ${record.month} ${record.year} sebesar Rp ${record.amount.toStringAsFixed(0)} telah diterima.',
      );

      _auditService.logActivity(
        action: needsApproval ? 'PENDING_APPROVAL' : 'PAYMENT',
        domain: 'FINANCE',
        description: needsApproval
            ? 'Pembayaran SPP ${record.month} ${record.year} Rp ${record.amount.toStringAsFixed(0)} menunggu approval'
            : 'Pembayaran SPP ${record.month} ${record.year} Rp ${record.amount.toStringAsFixed(0)} oleh ${record.studentId}',
      );
    } catch (e) {
      debugPrint("Error addSppPayment: $e");
      rethrow;
    }
  }

  Future<void> _sendPaymentNotification({
    required String studentId,
    required String title,
    required String content,
  }) async {
    try {
      final id = "NOTIF_${DateTime.now().millisecondsSinceEpoch}";
      final sql = """
        INSERT INTO announcements (id, title, content, target_role, created_at)
        VALUES (?, ?, ?, 'orang_tua', ?)
      """;
      await _d1Service.query(sql, params: [
        id,
        title,
        "[$studentId] $content", // Prefix dengan studentId agar bisa difilter di sisi orang tua jika perlu
        DateTime.now().toIso8601String()
      ]);
    } catch (e) {
      debugPrint("Error _sendPaymentNotification: $e");
    }
  }

  Future<List<Savings>> fetchSavingsByStudent(String studentId) async {
    try {
      final sql = """
        SELECT sv.*, s.name as student_name
        FROM tabungan sv
        JOIN students s ON sv.siswa_id = s.id
        WHERE sv.siswa_id = ?
        ORDER BY sv.tanggal DESC
      """;
      final results = await _d1Service.query(sql, params: [studentId]);
      return results.map((e) => Savings.fromJson(e)).toList();
    } catch (e) {
      debugPrint("Error fetchSavingsByStudent: $e");
      return [];
    }
  }

  Future<FinanceReport> fetchFinanceReport() async {
    try {
      final now = DateTime.now();
      
      final sppSum = await _d1Service.query("SELECT SUM(amount) as total FROM pembayaran_spp WHERE status = 'lunas'");
      final savingsSum = await _d1Service.query("SELECT SUM(amount) as total FROM tabungan WHERE jenis = 'setor'");
      final otherSum = await _d1Service.query("SELECT SUM(amount) as total FROM biaya_lainnya WHERE status = 'lunas'");
      final expSum = await _d1Service.query("SELECT SUM(amount) as total FROM pengeluaran_operasional");
      
      return FinanceReport(
        totalSppIn: (sppSum.isNotEmpty ? (sppSum.first['total'] ?? 0) : 0).toDouble(),
        totalSavings: (savingsSum.isNotEmpty ? (savingsSum.first['total'] ?? 0) : 0).toDouble(),
        totalOtherFees: (otherSum.isNotEmpty ? (otherSum.first['total'] ?? 0) : 0).toDouble(),
        totalExpenses: (expSum.isNotEmpty ? (expSum.first['total'] ?? 0) : 0).toDouble(),
        month: now.month.toString().padLeft(2, '0'),
        year: now.year.toString(),
      );
    } catch (e) {
      debugPrint("Error fetchFinanceReport: $e");
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> fetchRecentTransactions({int limit = 10}) async {
    try {
      const sql = """
        SELECT 'pemasukan' as type, 'SPP' as category, s.name as description, amount, tanggal_bayar as date 
        FROM pembayaran_spp p JOIN students s ON p.siswa_id = s.id
        UNION ALL
        SELECT 'pemasukan' as type, 'Tabungan' as category, s.name as description, amount, tanggal as date 
        FROM tabungan t JOIN students s ON t.siswa_id = s.id WHERE jenis = 'setor'
        UNION ALL
        SELECT 'pengeluaran' as type, kategori as category, name as description, amount, tanggal as date 
        FROM pengeluaran_operasional WHERE is_active = 1
        ORDER BY date DESC LIMIT ?
      """;
      final results = await _d1Service.query(sql, params: [limit]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint("Error fetchRecentTransactions: $e");
      return [];
    }
  }

  Future<double> getSppAmount(String? levelStr) async {
    final d1 = D1Service();
    final res = await d1.query("SELECT spp_nominal_x, spp_nominal_xi, spp_nominal_xii FROM system_settings WHERE id = 1 LIMIT 1");
    
    double x = 250000;
    double xi = 275000;
    double xii = 300000;

    if (res.isNotEmpty) {
      x = (res.first['spp_nominal_x'] ?? 250000).toDouble();
      xi = (res.first['spp_nominal_xi'] ?? 275000).toDouble();
      xii = (res.first['spp_nominal_xii'] ?? 300000).toDouble();
    }

    final level = int.tryParse(levelStr ?? '') ?? (levelStr == 'X' ? 10 : levelStr == 'XI' ? 11 : levelStr == 'XII' ? 12 : 10);
    switch (level) {
      case 10: return x;
      case 11: return xi;
      case 12: return xii;
      default: return x;
    }
  }

  Future<List<OtherFee>> fetchOtherFees() async {
    try {
      const sql = "SELECT * FROM biaya_lainnya ORDER BY tenggat_waktu DESC";
      final results = await _d1Service.query(sql);
      return results.map((e) => OtherFee.fromJson(e)).toList();
    } catch (e) {
      debugPrint("Error fetchOtherFees: $e");
      return [];
    }
  }

  Future<void> payOtherFee(String feeId) async {
    try {
      // Ambil detail tagihan dulu untuk notifikasi
      final feeResult = await _d1Service.query("SELECT * FROM biaya_lainnya WHERE id = ?", params: [feeId]);
      if (feeResult.isEmpty) return;
      final fee = feeResult.first;

      const sql = "UPDATE biaya_lainnya SET status = 'lunas' WHERE id = ?";
      await _d1Service.query(sql, params: [feeId]);

      // Kirim Notifikasi
      await _sendPaymentNotification(
        studentId: fee['siswa_id'],
        title: 'Pembayaran Tagihan Berhasil',
        content: 'Pembayaran tagihan "${fee['name']}" sebesar Rp ${fee['amount']} telah berhasil diverifikasi. Terima kasih.',
      );
    } catch (e) {
      debugPrint("Error payOtherFee: $e");
      rethrow;
    }
  }

  Future<void> addOtherFees({
    required String name,
    required double amount,
    required DateTime dueDate,
    required String targetType, // 'all', 'grade_10', 'grade_11', 'grade_12', 'specific'
    List<String>? specificStudentIds,
  }) async {
    try {
      String filterSql = "";
      List<dynamic> params = [];

      if (targetType == 'all') {
        filterSql = "WHERE is_active = 1";
      } else if (targetType.startsWith('grade_')) {
        final level = targetType.split('_')[1];
        filterSql = "WHERE is_active = 1 AND class_id IN (SELECT id FROM classes WHERE SUBSTR(name, 1, instr(name, ' ') - 1) = ? OR name LIKE ?)";
        params = [level, "$level %"];
      } else if (targetType == 'specific' && specificStudentIds != null) {
        filterSql = "WHERE id IN (${specificStudentIds.map((_) => '?').join(',')})";
        params = specificStudentIds;
      }

      final studentResults = await _d1Service.query("SELECT id FROM students $filterSql", params: params);
      
      for (var student in studentResults) {
        final feeId = "FEE_${DateTime.now().millisecondsSinceEpoch}_${student['id'].toString().substring(0, 4)}";
        await _d1Service.query("""
          INSERT INTO biaya_lainnya (id, name, amount, siswa_id, tenggat_waktu, status)
          VALUES (?, ?, ?, ?, ?, 'belum')
        """, params: [
          feeId,
          name,
          amount,
          student['id'],
          dueDate.toIso8601String()
        ]);
      }
    } catch (e) {
      debugPrint("Error addOtherFees: $e");
      rethrow;
    }
  }

  Future<List<OperationalExpense>> fetchOperationalExpenses() async {
    try {
      const sql = "SELECT * FROM pengeluaran_operasional WHERE is_active = 1 ORDER BY tanggal DESC";
      final results = await _d1Service.query(sql);
      return results.map((e) => OperationalExpense.fromJson(e)).toList();
    } catch (e) {
      debugPrint("Error fetchOperationalExpenses: $e");
      return [];
    }
  }

  Future<void> addOperationalExpense(OperationalExpense expense) async {
    try {
      const sql = "INSERT INTO pengeluaran_operasional (id, name, amount, tanggal, kategori) VALUES (?, ?, ?, ?, ?)";
      await _d1Service.query(sql, params: [
        expense.id,
        expense.description,
        expense.amount,
        expense.date.toIso8601String(),
        expense.category
      ]);
    } catch (e) {
      debugPrint("Error addOperationalExpense: $e");
      rethrow;
    }
  }

  Future<void> updateOperationalExpense(OperationalExpense expense) async {
    try {
      const sql = "UPDATE pengeluaran_operasional SET name = ?, amount = ?, tanggal = ?, kategori = ? WHERE id = ?";
      await _d1Service.query(sql, params: [
        expense.description,
        expense.amount,
        expense.date.toIso8601String(),
        expense.category,
        expense.id
      ]);
    } catch (e) {
      debugPrint("Error updateOperationalExpense: $e");
      rethrow;
    }
  }

  Future<void> deleteOperationalExpense(String id) async {
    try {
      await _d1Service.query("UPDATE pengeluaran_operasional SET is_active = 0 WHERE id = ?", params: [id]);
    } catch (e) {
      debugPrint("Error deleteOperationalExpense: $e");
      rethrow;
    }
  }

  Future<void> addSavings(Savings savings) async {
    try {
      final id = "SAV_${DateTime.now().millisecondsSinceEpoch}";
      const sql = "INSERT INTO tabungan (id, siswa_id, amount, tanggal, jenis) VALUES (?, ?, ?, ?, ?)";
      await _d1Service.query(sql, params: [
        id,
        savings.studentId,
        savings.amount,
        savings.savedAt.toIso8601String(),
        savings.type
      ]);

      // Kirim Notifikasi
      final isSetor = savings.type == 'setor';
      await _sendPaymentNotification(
        studentId: savings.studentId,
        title: isSetor ? 'Setoran Tabungan Berhasil' : 'Penarikan Tabungan Berhasil',
        content: '${isSetor ? "Setoran" : "Penarikan"} tabungan sebesar Rp ${savings.amount.toStringAsFixed(0)} telah berhasil dicatat. Saldo Anda telah diperbarui.',
      );
    } catch (e) {
      debugPrint("Error addSavings: $e");
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getWaliKelasFinance(String classId) async {
    try {
      final sql = """
        SELECT s.id, s.nis, s.name,
          COALESCE(SUM(CASE WHEN sp.status != 'lunas' THEN sp.amount ELSE 0 END), 0) as spp_total,
          COALESCE(SUM(CASE WHEN sp.status = 'lunas' THEN sp.amount ELSE 0 END), 0) as spp_paid,
          COALESCE(SUM(CASE WHEN bl.status != 'lunas' THEN bl.amount ELSE 0 END), 0) as other_due,
          COALESCE(MAX(sp.tanggal_bayar), '-') as last_payment_date,
          CASE
            WHEN SUM(CASE WHEN sp.status = 'lunas' THEN 1 ELSE 0 END) = COUNT(sp.id) AND COUNT(sp.id) > 0 THEN 'lunas'
            WHEN SUM(CASE WHEN sp.status = 'lunas' OR sp.status = 'cicilan' THEN 1 ELSE 0 END) > 0 THEN 'cicilan'
            ELSE 'belum_bayar'
          END as spp_status
        FROM students s
        LEFT JOIN pembayaran_spp sp ON s.id = sp.siswa_id
        LEFT JOIN biaya_lainnya bl ON s.id = bl.siswa_id
        WHERE s.class_id = ? AND s.is_active = 1
        GROUP BY s.id, s.nis, s.name
        ORDER BY s.name
      """;
      final results = await _d1Service.query(sql, params: [classId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint("Error getWaliKelasFinance: $e");
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getPendingApprovals() async {
    try {
      final sql = """
        SELECT pv.*, sp.siswa_id, s.name as student_name, sp.bulan, sp.tahun, sp.amount
        FROM payment_verifications pv
        JOIN pembayaran_spp sp ON pv.payment_id = sp.id
        JOIN students s ON sp.siswa_id = s.id
        WHERE pv.status = 'pending'
        ORDER BY pv.created_at DESC
      """;
      final results = await _d1Service.query(sql);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint("Error getPendingApprovals: $e");
      return [];
    }
  }

  Future<void> approvePayment(String verificationId, String approvedBy) async {
    try {
      final sql = """
        UPDATE payment_verifications
        SET status = 'verified', verified_by = ?, verified_at = datetime('now')
        WHERE id = ?
      """;
      await _d1Service.query(sql, params: [approvedBy, verificationId]);

      await _d1Service.query("""
        UPDATE pembayaran_spp SET status = 'lunas', needs_approval = 0, approved_by = ?, approved_at = datetime('now')
        WHERE id = (SELECT payment_id FROM payment_verifications WHERE id = ?)
      """, params: [approvedBy, verificationId]);

      _auditService.logActivity(
        action: 'APPROVE',
        domain: 'FINANCE',
        description: 'Approval pembayaran $verificationId oleh $approvedBy',
      );
    } catch (e) {
      debugPrint("Error approvePayment: $e");
      rethrow;
    }
  }

  Future<void> rejectPayment(String verificationId, String notes) async {
    try {
      await _d1Service.query("""
        UPDATE payment_verifications
        SET status = 'rejected', notes = ?, verified_at = datetime('now')
        WHERE id = ?
      """, params: [notes, verificationId]);
    } catch (e) {
      debugPrint("Error rejectPayment: $e");
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> fetchActiveStudentsForPayment() async {
    try {
      final sql = """
        SELECT s.id, s.nis, s.name, c.name as kelas_nama
        FROM students s
        JOIN classes c ON s.class_id = c.id
        WHERE s.is_active = 1
        ORDER BY s.name
      """;
      final results = await _d1Service.query(sql);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint("Error fetchActiveStudentsForPayment: $e");
      return [];
    }
  }

}
