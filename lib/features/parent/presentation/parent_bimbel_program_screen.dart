import 'package:flutter/material.dart';
import '../services/parent_service.dart';
import '../../../core/mixins/safe_async_mixin.dart';
import '../../../core/theme/app_colors.dart';

class ParentBimbelProgramScreen extends StatefulWidget {
  final String studentId;
  const ParentBimbelProgramScreen({super.key, required this.studentId});

  @override
  State<ParentBimbelProgramScreen> createState() => _ParentBimbelProgramScreenState();
}

class _ParentBimbelProgramScreenState extends State<ParentBimbelProgramScreen> with SafeAsync {
  final _parentService = ParentService();
  List<Map<String, dynamic>> _programs = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await safeCall(
      context: context,
      action: () async {
        final data = await _parentService.getStudentBimbelDetail(widget.studentId);
        setState(() => _programs = data);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bimbingan Belajar Terdaftar', style: TextStyle(fontSize: 16)),
        backgroundColor: AppColors.blueGM,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : _programs.isEmpty
              ? const Center(child: Text('Anak Anda belum terdaftar di program bimbel.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _programs.length,
                  itemBuilder: (context, index) {
                    final prog = _programs[index];
                    final tutor = prog['teacher_name'] ?? 'Tutor Eksternal';

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.blueLight.withValues(alpha: 0.3))),
                      child: ListTile(
                        leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.blueLight.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)), child: Icon(Icons.star, color: AppColors.blueGM)),
                        title: Text(prog['program_name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Tutor: $tutor\nStatus: Aktif'),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
    );
  }
}
