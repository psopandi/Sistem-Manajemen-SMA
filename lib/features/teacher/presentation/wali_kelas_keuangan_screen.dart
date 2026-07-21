import 'package:flutter/material.dart';
import '../../finance/services/finance_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/mixins/safe_async_mixin.dart';

class WaliKelasKeuanganScreen extends StatefulWidget {
  final String classId;
  final String className;
  const WaliKelasKeuanganScreen({super.key, required this.classId, required this.className});

  @override
  State<WaliKelasKeuanganScreen> createState() => _WaliKelasKeuanganScreenState();
}

class _WaliKelasKeuanganScreenState extends State<WaliKelasKeuanganScreen> with SafeAsync<WaliKelasKeuanganScreen> {
  final _financeService = FinanceService();
  List<Map<String, dynamic>> _students = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final data = await _financeService.getWaliKelasFinance(widget.classId);
      if (mounted) setState(() {
        _students = data;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      appBar: AppBar(
        title: Text('Keuangan: ${widget.className}'),
        backgroundColor: AppColors.blueWK,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _students.length,
                itemBuilder: (context, index) => _buildStudentCard(_students[index]),
              ),
            ),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> student) {
    final name = student['name'] ?? '-';
    final nis = student['nis'] ?? '-';
    final sppStatus = student['spp_status'] ?? 'belum_bayar';
    final sppAmount = student['spp_total'] ?? 0;
    final sppPaid = student['spp_paid'] ?? 0;
    final otherDue = student['other_due'] ?? 0;
    final lastPayment = student['last_payment_date'] ?? '-';

    final color = switch (sppStatus.toString()) {
      'lunas' => Colors.green,
      'cicilan' => Colors.orange,
      _ => Colors.red,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Text(name.toString().isNotEmpty ? name.toString()[0].toUpperCase() : '?', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      Text('NIS: $nis', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    sppStatus.toString().toUpperCase(),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              children: [
                _infoChip('Tagihan SPP', 'Rp ${_fmt(sppAmount)}', Colors.blue),
                const SizedBox(width: 8),
                _infoChip('Terbayar', 'Rp ${_fmt(sppPaid)}', Colors.green),
                const SizedBox(width: 8),
                _infoChip('Lainnya', 'Rp ${_fmt(otherDue)}', Colors.orange),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.calendar_today, size: 12, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text('Bayar terakhir: $lastPayment', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: TextStyle(fontSize: 9, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

  String _fmt(dynamic val) {
    final n = (val is num) ? val.toDouble() : double.tryParse('$val') ?? 0;
    return '${n.toStringAsFixed(0)}';
  }
}
