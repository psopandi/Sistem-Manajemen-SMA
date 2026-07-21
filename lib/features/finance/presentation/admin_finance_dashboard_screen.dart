import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/mixins/safe_async_mixin.dart';
import '../../../core/network/d1_service.dart';
import '../../../core/providers/auth_provider.dart';
import 'finance_spp_payment.dart';
import 'finance_operational_expenses.dart';
import 'finance_reports.dart';
import 'finance_student_savings.dart';
import 'finance_config_screen.dart';
import '../services/finance_service.dart';
import '../models/finance_models.dart';
import '../../../shared/widgets/shared_top_bar.dart';
import '../../../shared/widgets/shared_sidebar.dart';

class AdminFinanceDashboardScreen extends ConsumerStatefulWidget {
  const AdminFinanceDashboardScreen({super.key});

  @override
  ConsumerState<AdminFinanceDashboardScreen> createState() => _AdminFinanceDashboardScreenState();
}

class _AdminFinanceDashboardScreenState extends ConsumerState<AdminFinanceDashboardScreen> with SafeAsync {
  int _selectedIndex = 0;
  final _d1Service = D1Service();
  final _financeService = FinanceService();
  FinanceReport? _report;
  List<Map<String, dynamic>> _recentTransactions = [];
  int _sppPaid = 0;
  int _sppTotal = 0;

  final List<Map<String, dynamic>> _menuItems = [
    {'title': 'Dashboard Keuangan', 'icon': Icons.account_balance_wallet_outlined},
    {'title': 'Pembayaran dan Lainnya', 'icon': Icons.payments_outlined},
    {'title': 'Tabungan Siswa', 'icon': Icons.account_balance_wallet_outlined},
    {'title': 'Pengeluaran Operasional', 'icon': Icons.money_off_csred_outlined},
    {'title': 'Laporan & Rekap', 'icon': Icons.analytics_outlined},
    {'title': 'Konfigurasi Biaya', 'icon': Icons.settings_applications_outlined},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchDashboardData();
    });
  }

  Future<void> _fetchDashboardData() async {
    await safeCall(
      context: context,
      action: () async {
        final user = ref.read(authProvider).user;
        if (user != null) {
          final results = await Future.wait([
            _financeService.fetchFinanceReport(),
            _financeService.fetchRecentTransactions(),
            _d1Service.query("SELECT COUNT(*) as total FROM students WHERE is_active = 1"),
            _d1Service.query("SELECT COUNT(*) as paid FROM pembayaran_spp WHERE status = 'lunas'"),
          ]);
          setState(() {
            _report = results[0] as FinanceReport?;
            _recentTransactions = results[1] as List<Map<String, dynamic>>;
            final sppTotalResult = (results[2] as List<dynamic>);
            final sppPaidResult = (results[3] as List<dynamic>);
            _sppTotal = sppTotalResult.isNotEmpty ? ((sppTotalResult.first as Map)['total'] ?? 0) as int : 0;
            _sppPaid = sppPaidResult.isNotEmpty ? ((sppPaidResult.first as Map)['paid'] ?? 0) as int : 0;
          });
        }
      },
    );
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
              accentColor: Colors.green.shade700,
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
          accentColor: Colors.green.shade700,
        ),
      ) : null,
    );
  }

  Widget _getCurrentScreen() {
    switch (_selectedIndex) {
      case 0: return _buildMainContent();
      case 1: return const FinanceSppPayment(); // Akan saya update isinya
      case 2: return const FinanceStudentSavings();
      case 3: return const FinanceOperationalExpenses();
      case 4: return const FinanceReports();
      case 5: return const FinanceConfigScreen();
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
            'Posisi Keuangan',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.blueSA),
          ),
          const SizedBox(height: 24),
          if (_report != null)
            GridView.count(
              crossAxisCount: screenWidth > 800 ? 4 : 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 2.0,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildStatCard(Colors.blue, 'Rp ${_report!.netIncome.toStringAsFixed(0)}', 'Saldo Kas', Icons.account_balance),
                _buildStatCard(Colors.green, 'Rp ${_report!.totalSpp.toStringAsFixed(0)}', 'Pemasukan SPP', Icons.arrow_downward),
                _buildStatCard(Colors.red, 'Rp ${_report!.totalOperationalExpenses.toStringAsFixed(0)}', 'Pengeluaran', Icons.arrow_upward),
                _buildStatCard(Colors.orange, 'Rp ${_report!.totalOtherFees.toStringAsFixed(0)}', 'Lainnya', Icons.payments_outlined),
              ],
            ),
          const SizedBox(height: 24),
          
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kolom Kiri: Tabel Transaksi
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10)],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Transaksi Terbaru', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.blueSA)),
                          TextButton(
                            onPressed: () => setState(() => _selectedIndex = 4), 
                            child: const Text('Lihat Semua'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_recentTransactions.isEmpty)
                        const Center(child: Padding(
                          padding: EdgeInsets.all(40.0),
                          child: Text('Belum ada riwayat transaksi'),
                        ))
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _recentTransactions.length,
                          separatorBuilder: (context, index) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final tx = _recentTransactions[index];
                            final isIncome = tx['type'] == 'pemasukan';
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: isIncome ? Colors.green.shade50 : Colors.red.shade50,
                                child: Icon(
                                  isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                                  color: isIncome ? Colors.green : Colors.red,
                                  size: 18,
                                ),
                              ),
                              title: Text(tx['description'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              subtitle: Text('${tx['category']} • ${tx['date'].toString().split('T')[0]}', style: const TextStyle(fontSize: 11)),
                              trailing: Text(
                                '${isIncome ? "+" : "-"} Rp ${tx['amount'].toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isIncome ? Colors.green.shade700 : Colors.red.shade700,
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),
              // Kolom Kanan: Summary/Quick Actions
              Expanded(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [AppColors.blueSA, Colors.green.shade400]),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Analisis SPP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text('${_sppTotal > 0 ? (_sppPaid * 100 ~/ _sppTotal) : 0}% Terbayar', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 16),
                          LinearProgressIndicator(
                            value: _sppTotal > 0 ? _sppPaid / _sppTotal : 0,
                            backgroundColor: Colors.white.withValues(alpha: 0.2),
                            valueColor: const AlwaysStoppedAnimation(Colors.white),
                          ),
                          const SizedBox(height: 8),
                          Text('$_sppPaid dari $_sppTotal Siswa sudah lunas', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
