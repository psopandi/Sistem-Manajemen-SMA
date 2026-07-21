import 'package:flutter/material.dart';
import '../services/parent_service.dart';
import '../../../core/mixins/safe_async_mixin.dart';
import '../../../core/theme/app_colors.dart';

class ParentNilaiScreen extends StatefulWidget {
  final String studentId;
  const ParentNilaiScreen({super.key, required this.studentId});

  @override
  State<ParentNilaiScreen> createState() => _ParentNilaiScreenState();
}

class _ParentNilaiScreenState extends State<ParentNilaiScreen> with SafeAsync {
  final _parentService = ParentService();
  List<Map<String, dynamic>> _grades = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await safeCall(
      context: context,
      action: () async {
        final data = await _parentService.getStudentGrades(widget.studentId);
        setState(() => _grades = data);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nilai Tugas & Ujian', style: TextStyle(fontSize: 16)),
        backgroundColor: AppColors.blueGM,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : _grades.isEmpty
              ? const Center(child: Text('Belum ada data nilai.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _grades.length,
                  itemBuilder: (context, index) {
                    final grade = _grades[index];
                    final mapel = grade['mapel_nama'] ?? 'Mata Pelajaran';
                    final score = (grade['nilai'] ?? grade['score'] ?? 0).toString();
                    final category = grade['jenis_ujian'] ?? grade['type'] ?? 'Tugas';

                    return _buildNilaiCard(mapel, category, score);
                  },
                ),
    );
  }

  Widget _buildNilaiCard(String mapel, String jenis, String nilai) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: AppColors.blueLight.withValues(alpha: 0.1), child: Icon(Icons.assignment, color: AppColors.blueGM)),
        title: Text(mapel, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(jenis, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        trailing: Text(nilai, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.blueGM)),
      ),
    );
  }
}
