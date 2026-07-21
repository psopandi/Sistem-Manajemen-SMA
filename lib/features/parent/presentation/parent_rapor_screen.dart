import 'package:flutter/material.dart';
import '../services/parent_service.dart';
import '../../../core/theme/app_colors.dart';

class ParentRaporScreen extends StatefulWidget {
  final String studentId;
  final String studentName;
  const ParentRaporScreen({super.key, required this.studentId, required this.studentName});

  @override
  State<ParentRaporScreen> createState() => _ParentRaporScreenState();
}

class _ParentRaporScreenState extends State<ParentRaporScreen> {
  final _service = ParentService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _allGrades = [];
  Set<String> _semesters = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final grades = await _service.getStudentRapor(widget.studentId);
      if (mounted) setState(() {
        _allGrades = grades;
        _semesters = grades.map((g) => g['semester_name']?.toString() ?? 'Umum').toSet();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('Rapor: ${widget.studentName}'),
        backgroundColor: AppColors.blueGM,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.blueGM))
          : _allGrades.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.description_outlined, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('Belum ada data rapor.', style: TextStyle(color: Colors.grey)),
                ]))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: _semesters.map((sem) => _buildSemesterCard(sem)).toList(),
                ),
    );
  }

  Widget _buildSemesterCard(String semester) {
    final grades = _allGrades.where((g) => g['semester_name']?.toString() == semester).toList();
    final avg = grades.isEmpty
        ? 0.0
        : grades.map((g) => (g['score'] as num?)?.toDouble() ?? 0).reduce((a, b) => a + b) / grades.length;
    final kkm = grades.isNotEmpty ? (grades.first['kkm'] as num?)?.toDouble() ?? 75.0 : 75.0;
    final tuntasCount = grades.where((g) => ((g['score'] as num?)?.toDouble() ?? 0) >= kkm).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.blueKS, AppColors.blueGM]),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Semester $semester', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Row(children: [
                  _statChip('Rata-rata', avg.toStringAsFixed(1)),
                  const SizedBox(width: 12),
                  _statChip('Tuntas', '$tuntasCount/${grades.length}'),
                ]),
              ],
            ),
          ),
          ...grades.map((g) => _buildGradeRow(g, kkm)),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
      child: Text('$label: $value', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildGradeRow(Map<String, dynamic> g, double kkm) {
    final score = (g['score'] as num?)?.toDouble() ?? 0;
    final isTuntas = score >= kkm;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g['mapel_nama'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E293B))),
                Text('${g['type'] ?? '-'}', style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isTuntas ? AppColors.blueLight.withValues(alpha: 0.1) : Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              score.toStringAsFixed(0),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: isTuntas ? AppColors.blueGM : Colors.red,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Icon(isTuntas ? Icons.check_circle : Icons.cancel, size: 16, color: isTuntas ? AppColors.blueGM : Colors.red),
        ],
      ),
    );
  }
}
