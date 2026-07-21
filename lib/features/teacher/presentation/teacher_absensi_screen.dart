import 'package:flutter/material.dart';
import '../services/teacher_service.dart';
import '../../../core/mixins/safe_async_mixin.dart';
import '../../../core/network/d1_service.dart';

class TeacherAbsensiScreen extends StatefulWidget {
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String teacherId;

  const TeacherAbsensiScreen({
    super.key,
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.teacherId,
  });

  @override
  State<TeacherAbsensiScreen> createState() => _TeacherAbsensiScreenState();
}

class _TeacherAbsensiScreenState extends State<TeacherAbsensiScreen> with SafeAsync {
  final _d1Service = D1Service();
  final _teacherService = TeacherService();
  List<Map<String, dynamic>> _students = [];
  Map<String, String> _attendance = {}; // studentId -> status ('hadir', 'sakit', 'izin', 'alfa')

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
            _attendance[s['id']] = 'hadir'; // default hadir
          }
        });
      },
    );
  }

  Future<void> _saveAttendance() async {
    await safeCall(
      context: context,
      successMessage: 'Absensi berhasil disimpan',
      action: () async {
        final today = DateTime.now().toIso8601String().split('T')[0];
        for (var student in _students) {
          final studentId = student['id'];
          final status = _attendance[studentId] ?? 'hadir';
          await _d1Service.query(
            "INSERT OR REPLACE INTO attendance (id, student_id, class_id, teacher_id, date, status) VALUES (?, ?, ?, ?, ?, ?)",
            params: [
              'att_${studentId}_$today',
              studentId,
              widget.classId,
              widget.teacherId,
              today,
              status,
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Absensi ${widget.className}'),
            Text(widget.subjectName, style: const TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          if (!isLoading)
            IconButton(
              onPressed: _saveAttendance,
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
                final status = _attendance[student['id']];

                return ListTile(
                  title: Text(student['nama']),
                  subtitle: Text(student['nis']),
                  trailing: DropdownButton<String>(
                    value: status,
                    items: const [
                      DropdownMenuItem(value: 'hadir', child: Text('Hadir')),
                      DropdownMenuItem(value: 'sakit', child: Text('Sakit')),
                      DropdownMenuItem(value: 'izin', child: Text('Izin')),
                      DropdownMenuItem(value: 'alfa', child: Text('Alfa')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _attendance[student['id']] = val);
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}
