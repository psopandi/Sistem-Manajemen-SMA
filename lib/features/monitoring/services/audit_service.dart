import '../../../core/network/d1_service.dart';
import '../../../core/providers/d1_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final auditServiceProvider = Provider((ref) => AuditService(ref.read(d1ServiceProvider)));

class AuditService {
  final D1Service _d1Service;
  AuditService(this._d1Service);

  Future<List<Map<String, dynamic>>> fetchActivityLogs({
    int limit = 50,
    int offset = 0,
    String? roleFilter,
    String? domainFilter,
    String? dateFrom,
    String? dateTo,
  }) async {
    final conditions = <String>[];
    final params = <dynamic>[];

    if (domainFilter != null && domainFilter.isNotEmpty) {
      conditions.add("a.table_name = ?");
      params.add(domainFilter);
    }
    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add("a.created_at >= ?");
      params.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add("a.created_at <= ?");
      params.add(dateTo);
    }

    final where = conditions.isNotEmpty ? "WHERE ${conditions.join(' AND ')}" : "";
    final sql = """
      SELECT a.id, a.user_id, u.full_name as user_name, a.action, a.table_name as domain,
             a.description, a.created_at
      FROM audit_logs a
      LEFT JOIN users u ON a.user_id = u.id
      $where
      ORDER BY a.created_at DESC
      LIMIT ? OFFSET ?
    """;
    params.add(limit);
    params.add(offset);

    final results = await _d1Service.query(sql, params: params);
    return results.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> fetchDashboardStats() async {
    final results = await Future.wait([
      _d1Service.query("SELECT COUNT(*) as total FROM audit_logs"),
      _d1Service.query("SELECT COUNT(*) as total FROM audit_logs WHERE created_at >= datetime('now', '-24 hours')"),
      _d1Service.query("""
        SELECT COALESCE(u.full_name, a.user_id) as user_label, COUNT(*) as total
        FROM audit_logs a
        LEFT JOIN users u ON a.user_id = u.id
        WHERE a.created_at >= datetime('now', '-7 days')
        GROUP BY a.user_id
        ORDER BY total DESC
      """),
      _d1Service.query("""
        SELECT a.table_name as domain, COUNT(*) as total
        FROM audit_logs a
        WHERE a.created_at >= datetime('now', '-7 days')
        GROUP BY a.table_name
        ORDER BY total DESC
      """),
      _d1Service.query("""
        SELECT date(a.created_at) as day, COUNT(*) as total
        FROM audit_logs a
        WHERE a.created_at >= datetime('now', '-14 days')
        GROUP BY date(a.created_at)
        ORDER BY day ASC
      """),
    ]);

    return {
      'totalLogs': results[0].isNotEmpty ? results[0].first['total'] : 0,
      'last24h': results[1].isNotEmpty ? results[1].first['total'] : 0,
      'byRole': results[2],
      'byDomain': results[3],
      'dailyTrend': results[4],
    };
  }

  Future<void> logActivity({
    required String action,
    required String domain,
    String? description,
    String? userId,
    String? userName,
    String? roleCode,
  }) async {
    final id = 'act_${DateTime.now().millisecondsSinceEpoch}';
    await _d1Service.query("""
      INSERT INTO activity_logs (id, user_id, user_name, role_code, action, domain, description)
      VALUES (?, ?, ?, ?, ?, ?, ?)
    """, params: [
      id,
      userId,
      userName,
      roleCode,
      action,
      domain,
      description,
    ]);
  }

  Future<String> exportLogsCsv({
    String? roleFilter,
    String? domainFilter,
    String? dateFrom,
    String? dateTo,
  }) async {
    final logs = await fetchActivityLogs(
      limit: 5000,
      roleFilter: roleFilter,
      domainFilter: domainFilter,
      dateFrom: dateFrom,
      dateTo: dateTo,
    );

    final buffer = StringBuffer();
    buffer.writeln("ID,User,Action,Domain,Description,Time");
    for (final log in logs) {
      final time = (log['created_at'] ?? '').toString().replaceAll(',', ' ');
      buffer.writeln(
        "${log['id']},"
        "${_escapeCsv(log['user_name'] ?? log['user_id'] ?? '')},"
        "${log['action'] ?? ''},"
        "${log['domain'] ?? ''},"
        "${_escapeCsv(log['description'] ?? '')},"
        "$time",
      );
    }
    return buffer.toString();
  }

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
