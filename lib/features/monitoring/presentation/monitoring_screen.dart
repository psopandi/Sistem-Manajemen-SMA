import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../services/audit_service.dart';
import '../../../core/utils/context_extensions.dart';

class MonitoringScreen extends ConsumerStatefulWidget {
  const MonitoringScreen({super.key});

  @override
  ConsumerState<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends ConsumerState<MonitoringScreen> {
  late AuditService _auditService;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _recentLogs = [];
  String? _roleFilter;
  String? _domainFilter;

  @override
  void initState() {
    super.initState();
    _auditService = ref.read(auditServiceProvider);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _auditService.fetchDashboardStats(),
        _auditService.fetchActivityLogs(limit: 50, roleFilter: _roleFilter, domainFilter: _domainFilter),
      ]);
      if (mounted) {
        setState(() {
          _stats = results[0] as Map<String, dynamic>;
          _recentLogs = results[1] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 16),
                      _buildStatCards(),
                      const SizedBox(height: 16),
                      _buildTrendChart(),
                      const SizedBox(height: 16),
                      _buildActivitySection(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.blueWK, AppColors.blueWK.withValues(alpha: 0.8)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Monitoring Sistem', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${_stats['totalLogs'] ?? 0} total aktivitas tercatat', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildStatCards() {
    final byRole = (_stats['byRole'] as List?) ?? [];
    final byDomain = (_stats['byDomain'] as List?) ?? [];
    final recentCount = _recentLogs.length;

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _statCard('24 Jam', '${_stats['last24h'] ?? 0}', Icons.access_time, Colors.orange)),
            const SizedBox(width: 8),
            Expanded(child: _statCard('7 Hari', '${byRole.fold<int>(0, (s, r) => s + (r['total'] as int? ?? 0))}', Icons.trending_up, Colors.green)),
            const SizedBox(width: 8),
            Expanded(child: _statCard('Terbaru', '$recentCount', Icons.list, Colors.blue)),
          ],
        ),
        const SizedBox(height: 12),
        if (byRole.isNotEmpty) ...[
          _buildSectionTitle('Aktivitas per User (7 hari)', Icons.people),
          const SizedBox(height: 8),
          _buildSimpleBar(byRole, Colors.blue),
        ],
        if (byDomain.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildSectionTitle('Aktivitas per Domain (7 hari)', Icons.category),
          const SizedBox(height: 8),
          _buildSimpleBar(byDomain, Colors.teal),
        ],
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  Widget _buildSimpleBar(List data, Color baseColor) {
    final maxVal = (data.map((e) => e['total'] as int? ?? 0).reduce((a, b) => a > b ? a : b)).toDouble();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: Column(
        children: data.take(5).map((item) {
          final label = item['user_label'] ?? item['role_code'] ?? item['domain'] ?? '-';
          final total = (item['total'] as int?) ?? 0;
          final ratio = maxVal > 0 ? total / maxVal : 0.0;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(width: 80, child: Text('$label', style: TextStyle(fontSize: 12, color: Colors.grey.shade700))),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: ratio, backgroundColor: baseColor.withValues(alpha: 0.1), valueColor: AlwaysStoppedAnimation(baseColor)),
                  ),
                ),
                const SizedBox(width: 8),
                Text('$total', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTrendChart() {
    final trend = (_stats['dailyTrend'] as List?) ?? [];
    if (trend.isEmpty) return const SizedBox.shrink();
    final maxVal = trend.map((e) => e['total'] as int? ?? 0).reduce((a, b) => a > b ? a : b).toDouble();

    _buildSectionTitle('Tren 14 Hari', Icons.show_chart);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: SizedBox(
        height: 80,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: trend.map((item) {
            final total = (item['total'] as int?) ?? 0;
            final ratio = maxVal > 0 ? total / maxVal : 0.0;
            final day = (item['day'] as String?) ?? '';
            final label = day.length >= 5 ? day.substring(day.length - 5) : day;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('$total', style: TextStyle(fontSize: 8, color: Colors.grey.shade500)),
                    const SizedBox(height: 2),
                    Container(
                      height: 40 * ratio,
                      decoration: BoxDecoration(
                        color: AppColors.blueWK.withValues(alpha: 0.6 + 0.4 * ratio),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(label, style: TextStyle(fontSize: 7, color: Colors.grey.shade500)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade700),
        const SizedBox(width: 6),
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildActivitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionTitle('Aktivitas Terbaru', Icons.history),
            Row(
              children: [
                _buildFilterDropdown('Role', ['', 'SA', 'WK', 'OP', 'AK', 'GM', 'GB', 'OT'], _roleFilter, (v) {
                  setState(() => _roleFilter = v);
                  _loadData();
                }),
                const SizedBox(width: 8),
                _buildFilterDropdown('Domain', ['', 'LOGIN', 'QUERY', 'RLS', 'BACKUP', 'UPLOAD', 'ENCRYPT', 'DECRYPT'], _domainFilter, (v) {
                  setState(() => _domainFilter = v);
                  _loadData();
                }),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.file_download_outlined, size: 20),
                  tooltip: 'Ekspor CSV',
                  onPressed: _exportCsv,
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: _loadData,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_recentLogs.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Text('Belum ada aktivitas tercatat.', style: TextStyle(color: Colors.grey.shade500)),
          )
        else
          ..._recentLogs.map((log) => _buildLogCard(log)),
      ],
    );
  }

  Widget _buildFilterDropdown(String label, List<String> items, String? current, void Function(String?) onChanged) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: current ?? '',
          isDense: true,
          hint: Text(label, style: const TextStyle(fontSize: 12)),
          items: items.map((item) => DropdownMenuItem(
            value: item,
            child: Text(item.isEmpty ? 'Semua' : item, style: const TextStyle(fontSize: 12)),
          )).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildLogCard(Map<String, dynamic> log) {
    final domain = log['domain'] ?? '-';
    final action = log['action'] ?? '-';
    final desc = log['description'] ?? '';
    final role = log['role_code'] ?? '';
    final user = log['user_name'] ?? log['user_id'] ?? 'System';
    final time = (log['created_at'] ?? '').toString().split('.')[0].replaceAll('T', ' ');

    final color = switch (action.toString().toUpperCase()) {
      'INSERT' => Colors.green,
      'UPDATE' => Colors.blue,
      'DELETE' => Colors.red,
      'DENIED' => Colors.orange,
      'LOGIN' => Colors.purple,
      _ => Colors.grey,
    };

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(_iconForDomain(domain.toString()), size: 16, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(action, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
                      ),
                      const SizedBox(width: 6),
                      Text(domain, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      const Spacer(),
                      Text(role, style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontWeight: FontWeight.w500)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (desc.isNotEmpty)
                    Text(desc, style: TextStyle(fontSize: 12, color: Colors.grey.shade700), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(user, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                      const Spacer(),
                      Text(time, style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForDomain(String domain) {
    switch (domain.toUpperCase()) {
      case 'STUDENTS':
      case 'SISWA': return Icons.people;
      case 'TEACHERS': return Icons.school;
      case 'CLASSES': return Icons.meeting_room;
      case 'FINANCE':
      case 'KEUANGAN': return Icons.account_balance;
      case 'LOGIN':
      case 'AUTH': return Icons.login;
      case 'RLS': return Icons.security;
      case 'BACKUP': return Icons.backup;
      case 'UPLOAD': return Icons.upload_file;
      default: return Icons.info_outline;
    }
  }

  Future<void> _exportCsv() async {
    try {
      final csv = await _auditService.exportLogsCsv(
        roleFilter: _roleFilter,
        domainFilter: _domainFilter,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${csv.split('\n').length - 1} baris log siap di-export'),
          action: SnackBarAction(label: 'Copy', onPressed: () {
            // Copy to clipboard handled outside
          }),
        ),
      );
    } catch (e) {
      if (mounted) {
        context.showErrorSnackBar('Gagal mengexport log. Coba beberapa saat lagi.');
      }
    }
  }
}
