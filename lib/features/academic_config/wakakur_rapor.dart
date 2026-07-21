import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/network/d1_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/context_extensions.dart';

class WakakurRapor extends ConsumerStatefulWidget {
  const WakakurRapor({super.key});

  @override
  ConsumerState<WakakurRapor> createState() => _WakakurRaporState();
}

class _WakakurRaporState extends ConsumerState<WakakurRapor> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _d1Service = D1Service();
  
  String? _selectedLegerClassId;
  List<Map<String, dynamic>> _availableClasses = [];
  List<String> _legerSubjects = [];
  List<Map<String, dynamic>> _legerData = [];
  bool _isLegerLoading = false;

  List<Map<String, dynamic>> _readyClasses = [];
  int _pendingValidationCount = 0;
  bool _isValidationLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAvailableClasses();
    _loadGenerateTab();
    _loadValidationCount();
  }

  Future<void> _loadAvailableClasses() async {
    try {
      final results = await _d1Service.query("SELECT id, nama FROM classes ORDER BY nama ASC");
      if (mounted) setState(() {
        _availableClasses = results.cast<Map<String, dynamic>>();
        if (_availableClasses.isNotEmpty) {
          _selectedLegerClassId = _availableClasses.first['id'];
          _fetchLegerData();
        }
      });
    } catch (e) {
      debugPrint("Error loading classes: $e");
    }
  }

  /// Tab 1: Cari kelas yang siap generate rapor (semua nilai sudah lengkap)
  Future<void> _loadGenerateTab() async {
    try {
      final results = await _d1Service.query("""
        SELECT c.id as class_id, c.nama as class_name,
          (SELECT COUNT(*) FROM students WHERE class_id = c.id AND is_active = 1) as total_siswa
        FROM classes c
        WHERE NOT EXISTS (
          SELECT 1 FROM teaching_schedules ts
          JOIN subjects s ON ts.subject_id = s.id
          WHERE ts.class_id = c.id
          AND EXISTS (
            SELECT 1 FROM student_grades sg
            WHERE sg.subject_id = s.id AND sg.status != 'final'
          )
        )
        ORDER BY c.nama
      """);
      if (mounted) setState(() => _readyClasses = results.cast<Map<String, dynamic>>());
    } catch (e) {
      debugPrint("Error loading ready classes: $e");
    }
  }

  /// Tab 2: Hitung rapor yang menunggu validasi
  Future<void> _loadValidationCount() async {
    try {
      final results = await _d1Service.query(
        "SELECT COUNT(*) as count FROM reports WHERE status = 'draft'"
      );
      if (mounted) setState(() => _pendingValidationCount = results.isNotEmpty ? (results.first['count'] as int) : 0);
    } catch (e) {
      debugPrint("Error loading validation count: $e");
    }
  }

  Future<void> _fetchLegerData() async {
    if (_selectedLegerClassId == null) return;
    setState(() => _isLegerLoading = true);
    
    try {
      // 1. Ambil Mapel yang diajarkan di kelas ini
      final subjectResults = await _d1Service.query(
        "SELECT DISTINCT s.name FROM teaching_schedules ts JOIN subjects s ON ts.subject_id = s.id WHERE ts.class_id = ?",
        params: [_selectedLegerClassId]
      );
      final subjects = subjectResults.map((e) => e['name'].toString()).toList();

      // 2. Ambil Siswa dan Nilai Rata-rata per Mapel
      final legerSql = """
        SELECT 
          st.name as nama_siswa,
          sub.name as nama_mapel,
          AVG(sg.score) as nilai_rata
        FROM students st
        JOIN teaching_schedules ts ON ts.class_id = st.class_id
        JOIN subjects sub ON ts.subject_id = sub.id
        LEFT JOIN student_grades sg ON sg.student_id = st.id AND sg.subject_id = sub.id
        WHERE st.class_id = ?
        GROUP BY st.id, sub.id
        ORDER BY st.name ASC
      """;
      
      final results = await _d1Service.query(legerSql, params: [_selectedLegerClassId]);
      
      // Transform data ke format Leger (Satu baris per siswa)
      final Map<String, Map<String, dynamic>> pivotData = {};
      for (var row in results) {
        final studentName = row['nama_siswa'];
        if (!pivotData.containsKey(studentName)) {
          pivotData[studentName] = {'nama': studentName};
        }
        pivotData[studentName]![row['nama_mapel']] = (row['nilai_rata'] ?? 0.0);
      }

      if (mounted) setState(() {
        _legerSubjects = subjects;
        _legerData = pivotData.values.toList();
        _isLegerLoading = false;
      });
    } catch (e) {
      debugPrint("Error fetching leger: $e");
      if (mounted) setState(() => _isLegerLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // HEADER & TABBAR
        Container(
          padding: const EdgeInsets.only(left: 24, right: 24, top: 24),
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Manajemen E-rapot',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.blueWK),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TabBar(
                      controller: _tabController,
                      labelColor: Colors.teal.shade700,
                      unselectedLabelColor: Colors.grey,
                      indicatorColor: Colors.teal.shade700,
                      isScrollable: true,
                      tabs: const [
                        Tab(text: 'Generate Rapor'),
                        Tab(text: 'Validasi Rapor'),
                        Tab(text: 'Leger Nilai'),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _syncData(),
                    icon: const Icon(Icons.sync, size: 18),
                    label: const Text('Sinkronkan Data'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.teal.shade700,
                      side: BorderSide(color: Colors.teal.shade200),
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildGenerateTab(),
              _buildValidasiTab(),
              _buildLegerTab(),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 1: GENERATE RAPOR
  // ==========================================
  Widget _buildGenerateTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, color: Colors.amber),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Pastikan seluruh nilai harian, PTS, dan PAS sudah ter-input 100% pada Monitoring sebelum melakukan Generate.',
                  style: TextStyle(fontSize: 13, color: Colors.brown),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (_readyClasses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('Belum ada kelas yang siap generate rapor.', style: TextStyle(color: Colors.grey))),
          )
        else
          ..._readyClasses.map((c) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const Icon(Icons.class_, color: Colors.teal),
              title: Text(c['class_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${c['total_siswa']} siswa'),
              trailing: ElevatedButton(
                onPressed: () => _generateReport(c['class_id']),
                child: const Text('Generate Rapor'),
              ),
            ),
          )),
      ],
    );
  }

  Future<void> _generateReport(String classId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate Rapor'),
        content: const Text('Generate rapor untuk kelas ini?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Generate')),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final semResult = await _d1Service.query(
        "SELECT id FROM semesters WHERE is_active = 1 LIMIT 1"
      );
      if (semResult.isEmpty) throw Exception('Tidak ada semester aktif');
      final semesterId = semResult.first['id'];

      final students = await _d1Service.query(
        "SELECT id, nis, name FROM students WHERE class_id = ? AND is_active = 1",
        params: [classId]
      );

      int generated = 0;
      for (var student in students) {
        final grades = await _d1Service.query("""
          SELECT sg.subject_id, s.name as subject_name, AVG(sg.score) as avg_score
          FROM student_grades sg
          JOIN subjects s ON sg.subject_id = s.id
          WHERE sg.student_id = ? AND sg.semester_id = ?
          GROUP BY sg.subject_id
        """, params: [student['id'], semesterId]);

        if (grades.isEmpty) continue;

        final subjectScores = <String, dynamic>{};
        double totalScore = 0;
        for (var g in grades) {
          final score = (g['avg_score'] as num?)?.toDouble() ?? 0.0;
          subjectScores[g['subject_name'].toString()] = score;
          totalScore += score;
        }
        final finalScore = totalScore / grades.length;

        await _d1Service.query("""
          INSERT OR REPLACE INTO reports (id, student_id, semester_id, class_id, subject_scores, final_score, status, generated_at)
          VALUES (?, ?, ?, ?, ?, ?, 'draft', datetime('now'))
        """, params: [
          'rpt_${student['id']}_$semesterId',
          student['id'],
          semesterId,
          classId,
          jsonEncode(subjectScores),
          finalScore,
        ]);
        generated++;
      }

      if (mounted) {
        context.showSuccessSnackBar('Generate $generated rapor berhasil.');
        _loadGenerateTab();
        _loadValidationCount();
      }
    } catch (e) {
      if (mounted) {
        context.showErrorSnackBar('Gagal generate rapor. Coba beberapa saat lagi.');
      }
    }
  }

  Future<void> _syncData() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sync, size: 50, color: Colors.teal),
            SizedBox(height: 20),
            Text('Mensinkronkan data dengan Guru & Wali Kelas...'),
            SizedBox(height: 10),
            LinearProgressIndicator(),
          ],
        ),
      ),
    );

    try {
      await Future.wait([
        _loadAvailableClasses(),
        _loadGenerateTab(),
        _loadValidationCount(),
      ]);

      if (mounted) {
        Navigator.pop(context);
        context.showSuccessSnackBar('Sinkronisasi Data Berhasil!');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        context.showErrorSnackBar('Gagal sinkronisasi. Coba beberapa saat lagi.');
      }
    }
  }

  // ==========================================
  // TAB 2: VALIDASI RAPOR
  // ==========================================
  Widget _buildValidasiTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Text('Menunggu Tanda Tangan Digital: $_pendingValidationCount rapor',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              ElevatedButton(
                onPressed: _pendingValidationCount == 0 || _isValidationLoading
                    ? null
                    : () => _validateAllReports(),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
                child: _isValidationLoading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Validasi Semua yang Siap'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _pendingValidationCount == 0
              ? const Center(child: Text('Tidak ada rapor yang menunggu validasi.', style: TextStyle(color: Colors.grey)))
              : Center(child: Text('$_pendingValidationCount rapor siap divalidasi.', style: const TextStyle(fontSize: 16))),
        ),
      ],
    );
  }

  Future<void> _validateAllReports() async {
    setState(() => _isValidationLoading = true);
    try {
      await _d1Service.query("UPDATE reports SET status = 'validated', validated_at = CURRENT_TIMESTAMP WHERE status = 'draft'");
      if (mounted) {
        context.showSuccessSnackBar('Semua rapor berhasil divalidasi!');
        _loadValidationCount();
      }
    } catch (e) {
      if (mounted) {
        context.showErrorSnackBar('Gagal validasi. Coba beberapa saat lagi.');
      }
    } finally {
      if (mounted) setState(() => _isValidationLoading = false);
    }
  }

  // ==========================================
  // TAB 3: LEGER NILAI
  // ==========================================
  Widget _buildLegerTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedLegerClassId,
                    items: _availableClasses.map((e) => DropdownMenuItem(value: e['id'].toString(), child: Text('Kelas: ${e['nama']}'))).toList(),
                    onChanged: (val) {
                      setState(() => _selectedLegerClassId = val);
                      _fetchLegerData();
                    },
                    style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              if (_isLegerLoading) const CircularProgressIndicator(strokeWidth: 2),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _legerData.isEmpty ? null : () {}, // Implement Excel Export later
                icon: const Icon(Icons.download),
                label: const Text('Export Excel'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _legerData.isEmpty && !_isLegerLoading
            ? const Center(child: Text('Tidak ada data nilai untuk kelas ini.'))
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                    border: TableBorder.all(color: Colors.grey.shade200),
                    columns: [
                      const DataColumn(label: Text('No', style: TextStyle(fontWeight: FontWeight.bold))),
                      const DataColumn(label: Text('Nama Siswa', style: TextStyle(fontWeight: FontWeight.bold))),
                      ..._legerSubjects.map((s) => DataColumn(label: Text(s, style: const TextStyle(fontWeight: FontWeight.bold)))),
                      const DataColumn(label: Text('RATA2', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: List.generate(_legerData.length, (index) {
                      final student = _legerData[index];
                      double total = 0;
                      int count = 0;
                      
                      return DataRow(
                        cells: [
                          DataCell(Text('${index + 1}')),
                          DataCell(Text(student['nama'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold))),
                          ..._legerSubjects.map((s) {
                            final score = (student[s] ?? 0.0) as double;
                            if (score > 0) {
                              total += score;
                              count++;
                            }
                            return DataCell(Text(score > 0 ? score.toStringAsFixed(1) : '-'));
                          }),
                          DataCell(Text(count > 0 ? (total / count).toStringAsFixed(1) : '0.0', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue))),
                        ],
                      );
                    }),
                  ),
                ),
              ),
        ),
      ],
    );
  }
}
