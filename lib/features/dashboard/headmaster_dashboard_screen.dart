import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/d1_service.dart';
import '../../core/providers/auth_provider.dart';
import 'headmaster_academic_report.dart';
import 'headmaster_finance_report.dart';
import 'headmaster_announcement.dart';
import 'km_sign_reports_screen.dart';
import '../../shared/widgets/shared_top_bar.dart';
import '../../shared/widgets/shared_sidebar.dart';
import '../../core/theme/app_colors.dart';

class HeadmasterDashboardScreen extends ConsumerStatefulWidget {
  const HeadmasterDashboardScreen({super.key});

  @override
  ConsumerState<HeadmasterDashboardScreen> createState() => _HeadmasterDashboardScreenState();
}

class _HeadmasterDashboardScreenState extends ConsumerState<HeadmasterDashboardScreen> {
  final _d1Service = D1Service();
  int _selectedIndex = 0;
  bool _isLoading = true;
  
  int _totalSiswa = 0;
  final double _avgAttendance = 0.0; 
  String _totalFinance = "Rp 0";

  final List<Map<String, dynamic>> _menuItems = [
    {'title': 'Dashboard Utama', 'icon': Icons.dashboard_outlined},
    {'title': 'Laporan Akademik', 'icon': Icons.school_outlined},
    {'title': 'Laporan Keuangan', 'icon': Icons.account_balance_wallet_outlined},
    {'title': 'Pengumuman', 'icon': Icons.campaign_outlined},
    {'title': 'Counter-Sign Rapor', 'icon': Icons.edit_note_outlined},
  ];

  @override
  void initState() {
    super.initState();
    _fetchExecutiveSummary();
  }

  Future<void> _fetchExecutiveSummary() async {
    setState(() => _isLoading = true);
    try {
      final user = ref.read(authProvider).user;
      
      if (user != null) {
        final now = DateTime.now();
        final monthStr = now.month.toString().padLeft(2, '0');
        final yearStr = now.year.toString();
        
        final results = await Future.wait([
          _d1Service.query("SELECT COUNT(*) as count FROM students"),
          _d1Service.query(
            "SELECT SUM(amount) as total FROM pembayaran_spp WHERE paid_at LIKE ?",
            params: ["$yearStr-$monthStr%"]
          ),
        ]);
        
        final siswaData = results[0];
        final financeRes = results[1];
        final totalSiswa = siswaData.isNotEmpty ? (siswaData.first['count'] ?? 0) : 0;
        final totalMoney = financeRes.isNotEmpty ? (financeRes.first['total'] ?? 0) : 0;
        
        if (mounted) {
          setState(() {
            _totalSiswa = totalSiswa;
            _totalFinance = "Rp ${totalMoney.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}";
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
              accentColor: AppColors.blueKS,
            ),
          Expanded(
            child: Column(
              children: [
                SharedTopBar(title: _menuItems[_selectedIndex]['title']),
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                    ),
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
      drawer: !isDesktop ? Drawer(
        child: SharedSidebar(
          selectedIndex: _selectedIndex,
          menuItems: _menuItems,
          onItemSelected: (index) => setState(() => _selectedIndex = index),
          accentColor: AppColors.blueKS,
        ),
      ) : null,
    );
  }

  Widget _getCurrentScreen() {
    switch (_selectedIndex) {
      case 0: return _buildMainContent();
      case 1: return const HeadmasterAcademicReport();
      case 2: return const HeadmasterFinanceReport();
      case 3: return const HeadmasterAnnouncement();
      case 4: return const KmSignReportsScreen();
      default: return _buildMainContent();
    }
  }

  Widget _buildMainContent() {
    final screenWidth = MediaQuery.of(context).size.width;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Eksekutif',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.blueKS),
          ),
          const SizedBox(height: 24),
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else ...[
            GridView.count(
              crossAxisCount: screenWidth > 800 ? 4 : 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 2.2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildStatCard(Colors.blue, _totalSiswa.toString(), 'Siswa Aktif', Icons.people_alt),
                _buildStatCard(Colors.green, '$_avgAttendance%', 'Kehadiran', Icons.how_to_reg),
                _buildStatCard(Colors.orange, '0%', 'Ketuntasan', Icons.fact_check),
                _buildStatCard(Colors.purple, _totalFinance, 'Pemasukan', Icons.payments),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: const Text('Monitoring data sekolah secara real-time dari Cloudflare D1.'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatCard(Color color, String value, String title, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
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
    );
  }
}
