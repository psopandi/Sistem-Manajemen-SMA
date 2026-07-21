import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/d1_service.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/context_extensions.dart';

class KmSignReportsScreen extends ConsumerStatefulWidget {
  const KmSignReportsScreen({super.key});

  @override
  ConsumerState<KmSignReportsScreen> createState() => _KmSignReportsScreenState();
}

class _KmSignReportsScreenState extends ConsumerState<KmSignReportsScreen> {
  final _d1Service = D1Service();
  List<Map<String, dynamic>> _validatedReports = [];
  bool _isLoading = true;
  bool _isSigning = false;
  int _totalSigned = 0;

  @override
  void initState() {
    super.initState();
    _loadValidatedReports();
  }

  Future<void> _loadValidatedReports() async {
    setState(() => _isLoading = true);
    try {
      final results = await _d1Service.query("""
        SELECT r.*, s.name as student_name, s.nis, c.name as class_name,
               sem.nama as semester_name
        FROM reports r
        JOIN students s ON r.student_id = s.id
        JOIN classes c ON r.class_id = c.id
        JOIN semesters sem ON r.semester_id = sem.id
        WHERE r.status = 'validated'
        ORDER BY c.name, s.name
      """);
      if (mounted) setState(() => _validatedReports = List.from(results));
    } catch (e) {
      if (mounted) _showSnack('Gagal memuat data rapor. Coba beberapa saat lagi.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tanda Tangan Semua Rapor'),
        content: Text('Tanda tangani ${_validatedReports.length} rapor yang sudah divalidasi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tanda Tangan')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _isSigning = true);
    try {
      final user = ref.read(authProvider).user;
      await _d1Service.query("""
        UPDATE reports
        SET status = 'signed', signed_by_ks = ?, signed_at = datetime('now')
        WHERE status = 'validated'
      """, params: [user?.fullName ?? 'Kepala Madrasah']);
      if (mounted) {
        _showSnack('${_validatedReports.length} rapor berhasil ditandatangani!', success: true);
        _totalSigned += _validatedReports.length;
        _validatedReports.clear();
        if (mounted) setState(() {});
      }
    } catch (e) {
      if (mounted) _showSnack('Gagal menandatangani rapor. Coba beberapa saat lagi.');
    } finally {
      if (mounted) setState(() => _isSigning = false);
    }
  }

  Future<void> _signOne(String reportId) async {
    try {
      final user = ref.read(authProvider).user;
      await _d1Service.query("""
        UPDATE reports
        SET status = 'signed', signed_by_ks = ?, signed_at = datetime('now')
        WHERE id = ? AND status = 'validated'
      """, params: [user?.fullName ?? 'Kepala Madrasah', reportId]);
      if (mounted) {
        _showSnack('Rapor ditandatangani!', success: true);
        _totalSigned++;
        _validatedReports.removeWhere((r) => r['id'] == reportId);
        if (mounted) setState(() {});
      }
    } catch (e) {
      if (mounted) _showSnack('Gagal menandatangani rapor. Coba beberapa saat lagi.');
    }
  }

  void _showSnack(String msg, {bool success = false}) {
    if (success) {
      context.showSuccessSnackBar(msg);
    } else {
      context.showErrorSnackBar(msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            color: AppColors.blueKS,
            child: Row(
              children: [
                const Text('Counter-Sign Rapor',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                const Spacer(),
                Text('${_validatedReports.length} menunggu | $_totalSigned sudah',
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: (_validatedReports.isEmpty || _isSigning) ? null : _signAll,
                  icon: _isSigning
                      ? const SizedBox(width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.edit_note, size: 20),
                  label: const Text('Tanda Tangan Semua'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.blueKS,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.blueKS))
                : _validatedReports.isEmpty
                    ? const Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.check_circle_outline, size: 64, color: Colors.grey),
                          SizedBox(height: 12),
                          Text('Semua rapor sudah ditandatangani',
                              style: TextStyle(color: Colors.grey, fontSize: 16)),
                        ]),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _validatedReports.length,
                        itemBuilder: (_, i) {
                          final r = _validatedReports[i];
                          final score = (r['final_score'] as num?)?.toDouble() ?? 0;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              leading: CircleAvatar(
                                backgroundColor: AppColors.blueKS.withValues(alpha: 0.1),
                                child: Text(
                                  (r['student_name'] as String? ?? 'S')[0].toUpperCase(),
                                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.blueKS),
                                ),
                              ),
                              title: Text(r['student_name'] ?? '-',
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                '${r['nis'] ?? '-'}  |  ${r['class_name'] ?? '-'}  |  ${r['semester_name'] ?? '-'}'
                                '  |  Nilai: ${score.toStringAsFixed(1)}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                              trailing: ElevatedButton.icon(
                                onPressed: () => _signOne(r['id'] as String),
                                icon: const Icon(Icons.edit_note, size: 18),
                                label: const Text('TTD'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.blueKS,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  textStyle: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
