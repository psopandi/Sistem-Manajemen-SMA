import 'package:flutter/material.dart';
import '../services/parent_service.dart';
import 'parent_exam_schedule_screen.dart';
import 'parent_rapor_screen.dart';
import '../../../core/theme/app_colors.dart';

class ParentAkademikScreen extends StatefulWidget {
  final String studentId;
  final String studentName;
  final String classLevel;

  const ParentAkademikScreen({super.key, required this.studentId, required this.studentName, required this.classLevel});

  @override
  State<ParentAkademikScreen> createState() => _ParentAkademikScreenState();
}

class _ParentAkademikScreenState extends State<ParentAkademikScreen> with SingleTickerProviderStateMixin {
  final _service = ParentService();
  late TabController _tabController;
  bool _isLoading = true;
  List<Map<String, dynamic>> _grades = [];
  List<Map<String, dynamic>> _attendance = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _service.getStudentGrades(widget.studentId),
        _service.getStudentAttendanceHistory(widget.studentId),
      ]);
      if (mounted) setState(() {
        _grades = results[0] as List<Map<String, dynamic>>;
        _attendance = results[1] as List<Map<String, dynamic>>;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Akademik: ${widget.studentName}'),
        backgroundColor: AppColors.blueGM,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: Colors.white,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Nilai Siswa'),
            Tab(text: 'Absensi'),
            Tab(text: 'Jadwal Ujian'),
            Tab(text: 'Rapor'),
          ],
        ),
      ),
      backgroundColor: const Color(0xFFF8FAFC),
      body: _isLoading
        ? const Center(child: CircularProgressIndicator(color: AppColors.blueGM))
        : TabBarView(
            controller: _tabController,
            children: [
              _buildGradesTab(),
              _buildAttendanceTab(),
              ParentExamScheduleScreen(classLevel: widget.classLevel, studentName: widget.studentName),
              ParentRaporScreen(studentId: widget.studentId, studentName: widget.studentName),
            ],
          ),
    );
  }

  Widget _buildGradesTab() {
    if (_grades.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.assignment_outlined, size: 56, color: Colors.grey.shade300),
        const SizedBox(height: 8),
        const Text('Belum ada data nilai tersedia.', style: TextStyle(color: Colors.grey)),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _grades.length,
      itemBuilder: (context, index) {
        final g = _grades[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            title: Text(g['mapel_nama'] ?? 'Mata Pelajaran', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Jenis: ${g['type'] ?? g['jenis_ujian'] ?? '-'}'),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppColors.blueLight.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
              child: Text(
                '${g['score'] ?? g['nilai'] ?? 0}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.blueGM),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAttendanceTab() {
    if (_attendance.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.fact_check_outlined, size: 56, color: Colors.grey.shade300),
        const SizedBox(height: 8),
        const Text('Belum ada riwayat absensi.', style: TextStyle(color: Colors.grey)),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _attendance.length,
      itemBuilder: (_, i) {
        final a = _attendance[i];
        final status = a['status']?.toString().toLowerCase() ?? 'hadir';
        final (Color color, IconData icon, String label) = switch (status) {
          'hadir' => (Colors.green, Icons.check_circle, 'Hadir'),
          'sakit' => (Colors.blue, Icons.local_hospital, 'Sakit'),
          'izin' => (Colors.orange, Icons.note_add, 'Izin'),
          'alpha' => (Colors.red, Icons.cancel, 'Alpha'),
          _ => (Colors.grey, Icons.help, status),
        };
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Icon(icon, color: color, size: 28),
            title: Text(label, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 14)),
            subtitle: Text(a['date']?.toString().split('T')[0] ?? '-', style: const TextStyle(fontSize: 11)),
            trailing: a['notes'] != null && (a['notes'] as String).isNotEmpty
                ? Icon(Icons.info_outline, size: 16, color: Colors.grey.shade400)
                : null,
          ),
        );
      },
    );
  }
}
