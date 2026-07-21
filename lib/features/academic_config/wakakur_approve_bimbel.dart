import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/auth_provider.dart';
import '../teacher/services/bimbel_service.dart';
import '../../core/utils/context_extensions.dart';

class WakakurApproveBimbel extends ConsumerStatefulWidget {
  const WakakurApproveBimbel({super.key});

  @override
  ConsumerState<WakakurApproveBimbel> createState() => _WakakurApproveBimbelState();
}

class _WakakurApproveBimbelState extends ConsumerState<WakakurApproveBimbel> {
  final _service = BimbelService();
  List<Map<String, dynamic>> _pending = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  Future<void> _loadPending() async {
    setState(() => _isLoading = true);
    try {
      final data = await _service.fetchPendingApprovals();
      if (mounted) setState(() => _pending = data);
    } catch (e) {
      if (mounted) _showSnack('Gagal memuat data. Coba beberapa saat lagi.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _approveAll(String sessionId) async {
    try {
      final user = ref.read(authProvider).user;
      await _service.approveAllSession(sessionId, user?.id ?? '');
      if (mounted) {
        _showSnack('Semua progress disetujui!', success: true);
        _loadPending();
      }
    } catch (e) {
      if (mounted) _showSnack('Gagal menyetujui. Coba beberapa saat lagi.');
    }
  }

  Future<void> _approveOne(String progressId) async {
    try {
      final user = ref.read(authProvider).user;
      await _service.approveProgress(progressId, user?.id ?? '');
      if (mounted) {
        _showSnack('Disetujui!', success: true);
        _loadPending();
      }
    } catch (e) {
      if (mounted) _showSnack('Gagal menyetujui. Coba beberapa saat lagi.');
    }
  }

  Future<void> _rejectOne(String progressId) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Tolak Progress'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'Alasan penolakan (opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Tolak')),
          ],
        );
      },
    );
    if (reason == null) return;
    try {
      await _service.rejectProgress(progressId, reason: reason.isNotEmpty ? reason : null);
      if (mounted) {
        _showSnack('Ditolak!', success: true);
        _loadPending();
      }
    } catch (e) {
      if (mounted) _showSnack('Gagal menolak. Coba beberapa saat lagi.');
    }
  }

  void _showSnack(String msg, {bool success = false}) {
    if (success) {
      context.showSuccessSnackBar(msg);
    } else {
      context.showErrorSnackBar(msg);
    }
  }

  Widget _statusBadge(String status) {
    Color color;
    String label;
    switch (status) {
      case 'pending':
        color = Colors.orange;
        label = 'Pending';
        break;
      case 'approved':
        color = Colors.green;
        label = 'Approved';
        break;
      case 'rejected':
        color = Colors.red;
        label = 'Rejected';
        break;
      default:
        color = Colors.grey;
        label = 'Draft';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : _pending.isEmpty
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_circle_outline, size: 64, color: Colors.grey),
                    SizedBox(height: 12),
                    Text('Tidak ada pending approval',
                        style: TextStyle(color: Colors.grey, fontSize: 16)),
                  ]),
                )
              : _buildList(),
    );
  }

  Widget _buildList() {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final p in _pending) {
      final sessionId = p['session_id'] as String;
      grouped.putIfAbsent(sessionId, () => []);
      grouped[sessionId]!.add(p);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: grouped.entries.map((entry) {
        final items = entry.value;
        final first = items.first;
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(first['program_name'] ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text('Topik: ${first['topic'] ?? '-'}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                        Text('Tanggal: ${first['session_date'] ?? '-'}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _approveAll(entry.key),
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Setujui Semua'),
                    style: TextButton.styleFrom(foregroundColor: Colors.teal),
                  ),
                ]),
                const Divider(),
                ...items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: Colors.teal.shade50,
                          child: Text(
                            (item['student_name'] as String? ?? 'S')[0].toUpperCase(),
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: Colors.teal.shade700, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item['student_name'] ?? '-',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                              Text('NIS: ${item['nis'] ?? '-'}',
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                            ],
                          ),
                        ),
                        Text('${(item['score'] as num?)?.toStringAsFixed(0) ?? '-'}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(width: 8),
                        _statusBadge(item['status'] as String? ?? 'draft'),
                        const SizedBox(width: 8),
                        PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'approve') _approveOne(item['id'] as String);
                            if (v == 'reject') _rejectOne(item['id'] as String);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'approve',
                                child: ListTile(leading: Icon(Icons.check, color: Colors.green), title: Text('Setujui'))),
                            const PopupMenuItem(value: 'reject',
                                child: ListTile(leading: Icon(Icons.close, color: Colors.red), title: Text('Tolak'))),
                          ],
                        ),
                      ]),
                    )),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
