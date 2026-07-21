import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/d1_service.dart';
import '../../../core/providers/auth_provider.dart';
import 'operator_master_siswa.dart';
import 'operator_master_guru.dart';
import 'operator_master_kelas.dart';
import 'operator_master_mapel.dart';
import 'operator_master_tahun_ajaran.dart';
import 'operator_master_jurusan.dart';
import 'operator_master_ekskul.dart';
import 'operator_master_bimbel.dart';
import 'operator_peserta_bimbel.dart';
import '../../../shared/widgets/shared_top_bar.dart';
import '../../../shared/widgets/shared_sidebar.dart';
import '../../../core/theme/app_colors.dart';

class OperatorDashboardScreen extends ConsumerStatefulWidget {
  const OperatorDashboardScreen({super.key});

  @override
  ConsumerState<OperatorDashboardScreen> createState() => _OperatorDashboardScreenState();
}

class _OperatorDashboardScreenState extends ConsumerState<OperatorDashboardScreen> {
  final _d1Service = D1Service();
  int _selectedIndex = 0;
  bool _isLoading = true;
  Timer? _refreshTimer;

  int _totalSiswa = 0;
  int _totalGuru = 0;
  int _totalKelas = 0;
  int _totalMapel = 0;

  static const _green = AppColors.blueOT;

  final List<Map<String, dynamic>> _menuItems = [
    {'title': 'Dashboard', 'icon': Icons.dashboard_outlined, 'target': -1},
    {'title': 'Master Tahun Ajaran', 'icon': Icons.calendar_today_outlined, 'target': 1},
    {'title': 'Data Jurusan/Program', 'icon': Icons.account_tree_outlined, 'target': 2},
    {'title': 'Data Pegawai (Guru & TU)', 'icon': Icons.badge_outlined, 'target': 3},
    {'title': 'Data Siswa & Wali', 'icon': Icons.face_outlined, 'target': 4},
    {'title': 'Data Kelas', 'icon': Icons.class_outlined, 'target': 5},
    {'title': 'Data Mata Pelajaran', 'icon': Icons.library_books_outlined, 'target': 6},
    {'title': 'Master Ekstrakurikuler', 'icon': Icons.sports_basketball_outlined, 'target': 7},
    {'title': 'Master Program Bimbel', 'icon': Icons.auto_stories_outlined, 'target': 8},
    {'title': 'Peserta & Akun Bimbel', 'icon': Icons.how_to_reg_outlined, 'target': 9},
  ];

  @override
  void initState() {
    super.initState();
    _fetchStats();
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) => _fetchStats());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchStats() async {
    setState(() => _isLoading = true);
    try {
      final user = ref.read(authProvider).user;
      if (user != null) {
        final results = await Future.wait([
          _d1Service.query("SELECT COUNT(*) as count FROM students WHERE is_active = 1"),
          _d1Service.query("SELECT COUNT(*) as count FROM teachers WHERE is_active = 1"),
          _d1Service.query("SELECT COUNT(*) as count FROM classes"),
          _d1Service.query("SELECT COUNT(*) as count FROM subjects"),
        ]);
        if (mounted) {
          setState(() {
            List rs(int i) => results[i];
            _totalSiswa = (rs(0).isNotEmpty ? rs(0).first['count'] : 0) ?? 0;
            _totalGuru = (rs(1).isNotEmpty ? rs(1).first['count'] : 0) ?? 0;
            _totalKelas = (rs(2).isNotEmpty ? rs(2).first['count'] : 0) ?? 0;
            _totalMapel = (rs(3).isNotEmpty ? rs(3).first['count'] : 0) ?? 0;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      body: Row(
        children: [
          if (isDesktop)
            SharedSidebar(
              selectedIndex: _selectedIndex,
              menuItems: _menuItems,
              onItemSelected: (index) => setState(() => _selectedIndex = index),
              accentColor: _green,
            ),
          Expanded(
            child: Column(
              children: [
                SharedTopBar(title: _menuItems[_selectedIndex]['title']),
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(topLeft: Radius.circular(20)),
                    child: Container(
                      color: const Color(0xFFF4F7FE),
                      child: _getCurrentScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      drawer: !isDesktop
          ? Drawer(
              child: SharedSidebar(
                selectedIndex: _selectedIndex,
                menuItems: _menuItems,
                onItemSelected: (index) => setState(() => _selectedIndex = index),
                accentColor: _green,
              ),
            )
          : null,
    );
  }

  Widget _getCurrentScreen() {
    switch (_selectedIndex) {
      case 0: return _buildMainContent();
      case 1: return const OperatorMasterTahunAjaran();
      case 2: return const OperatorMasterJurusan();
      case 3: return const OperatorMasterGuru();
      case 4: return const OperatorMasterSiswa();
      case 5: return const OperatorMasterKelas();
      case 6: return const OperatorMasterMapel();
      case 7: return const OperatorMasterEkskul();
      case 8: return const OperatorMasterBimbel();
      case 9: return const OperatorPesertaBimbel();
      default: return _buildMainContent();
    }
  }

  Widget _buildMainContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dashboard Data Center',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _green),
          ),
          const SizedBox(height: 24),
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else
            _buildStatGrid(),
        ],
      ),
    );
  }

  Widget _buildStatGrid() {
    final screenWidth = MediaQuery.of(context).size.width;
    final entries = [
      (_totalSiswa, 'Siswa', Icons.groups, 4),
      (_totalGuru, 'Guru', Icons.badge, 3),
      (_totalKelas, 'Kelas', Icons.meeting_room, 5),
      (_totalMapel, 'Mapel', Icons.auto_stories, 6),
    ];

    return GridView.count(
      crossAxisCount: screenWidth > 800 ? 4 : 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 2.2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: entries.map((e) {
        final (count, label, icon, targetIndex) = e;
        return _buildStatCard(count.toString(), label, icon, targetIndex);
      }).toList(),
    );
  }

  Widget _buildStatCard(String value, String title, IconData icon, int targetIndex) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _selectedIndex = targetIndex),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
          ),
          child: Row(
            children: [
              Icon(icon, color: _green, size: 24),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
