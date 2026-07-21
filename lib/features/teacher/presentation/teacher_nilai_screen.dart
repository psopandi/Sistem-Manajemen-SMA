import 'package:flutter/material.dart';
import '../services/teacher_service.dart';
import '../../../core/mixins/safe_async_mixin.dart';
import '../../../core/network/d1_service.dart';

class TeacherNilaiScreen extends StatefulWidget {
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String jenisNilai; // 'Tugas', 'PTS', 'PAS'
  final String teacherId;

  const TeacherNilaiScreen({
    super.key,
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.jenisNilai,
    required this.teacherId,
  });

  @override
  State<TeacherNilaiScreen> createState() => _TeacherNilaiScreenState();
}

class _TeacherNilaiScreenState extends State<TeacherNilaiScreen> with SafeAsync {
  final _d1Service = D1Service();
  final _teacherService = TeacherService();
  List<Map<String, dynamic>> _students = [];
  Map<String, double> _scores = {}; // studentId -> score
  String? _activeSemesterId;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    await safeCall(
      context: context,
      action: () async {
        final data = await _teacherService.fetchStudentsByClass(widget.classId);
        setState(() {
          _students = data;
          for (var s in data) {
            _scores[s['id']] = 0.0;
          }
        });
      },
    );
  }

  Future<void> _saveScores() async {
    await safeCall(
      context: context,
      successMessage: 'Nilai ${widget.jenisNilai} berhasil disimpan',
      action: () async {
        if (_activeSemesterId == null) {
          final result = await _d1Service.query(
            "SELECT id FROM academic_years WHERE is_active = 1 LIMIT 1"
          );
          if (result.isEmpty) throw Exception('Tidak ada tahun ajaran aktif');
          _activeSemesterId = result.first['id'];
        }

        final type = switch (widget.jenisNilai) {
          'Tugas' => 'HARIAN',
          'PTS' => 'UTS',
          'PAS' => 'PAS',
          _ => 'HARIAN',
        };
        final now = DateTime.now().toIso8601String();

        for (var student in _students) {
          final studentId = student['id'];
          final score = _scores[studentId] ?? 0.0;
          await _d1Service.query(
            "INSERT OR REPLACE INTO student_grades (id, student_id, subject_id, semester_id, score, type, status, submitted_at, submitted_by) VALUES (?, ?, ?, ?, ?, ?, 'submitted', ?, ?)",
            params: [
              'gr_${studentId}_${widget.subjectId}_${_activeSemesterId}_$type',
              studentId,
              widget.subjectId,
              _activeSemesterId,
              score,
              type,
              now,
              widget.teacherId,
            ],
          );
        }
        if (mounted) Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Nilai ${widget.jenisNilai} - ${widget.className}'),
        actions: [
          if (!isLoading)
            IconButton(
              onPressed: _saveScores,
              icon: const Icon(Icons.save),
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _students.length,
              itemBuilder: (context, index) {
                final student = _students[index];
                
                return ListTile(
                  title: Text(student['nama']),
                  subtitle: Text(student['nis']),
                  trailing: SizedBox(
                    width: 60,
                    child: TextField(
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        hintText: '0',
                      ),
                      onChanged: (val) {
                        final score = double.tryParse(val) ?? 0.0;
                        _scores[student['id']] = score;
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
