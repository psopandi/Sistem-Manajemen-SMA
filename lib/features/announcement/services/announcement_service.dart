import 'dart:async';
import '../../../core/network/d1_service.dart';
import 'package:flutter/foundation.dart';
import '../models/announcement.dart';

class AnnouncementService {
  final _d1Service = D1Service();

  final _announcementController = StreamController<List<Announcement>>.broadcast();
  Timer? _pollTimer;
  int _lastCount = 0;

  bool _paused = false;

  /// Mulai polling periodik (30 detik)
  Stream<List<Announcement>> streamAnnouncements() {
    _startPolling();
    return _announcementController.stream;
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _fetchAndEmit();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_paused) _fetchAndEmit();
    });
  }

  /// Jeda polling saat app di background
  void pause() {
    _paused = true;
  }

  /// Lanjutkan polling saat app kembali ke foreground
  void resume() {
    _paused = false;
    _fetchAndEmit();
  }

  Future<void> _fetchAndEmit() async {
    try {
      final results = await _d1Service.query("SELECT * FROM announcements ORDER BY created_at DESC LIMIT 50");
      final list = results.map((json) => Announcement.fromJson(json)).toList();
      if (!_announcementController.isClosed) {
        _announcementController.add(list);
        _lastCount = list.length;
      }
    } catch (e) {
      debugPrint('Error polling announcements: $e');
    }
  }

  /// Deteksi apakah ada pengumuman baru sejak terakhir di-load
  Future<bool> hasNewAnnouncements() async {
    try {
      final results = await _d1Service.query("SELECT COUNT(*) as count FROM announcements");
      final count = results.isNotEmpty ? (results.first['count'] as int) : 0;
      return count > _lastCount;
    } catch (e) {
      return false;
    }
  }

  Future<List<Announcement>> getAnnouncements() async {
    try {
      final sql = "SELECT * FROM announcements ORDER BY created_at DESC";
      final results = await _d1Service.query(sql);
      return results.map((json) => Announcement.fromJson(json)).toList();
    } catch (e) {
      debugPrint('Error fetching announcements: $e');
      return [];
    }
  }

  Future<bool> createAnnouncement(Announcement announcement) async {
    try {
      final sql = "INSERT INTO announcements (id, title, content, target_role, created_at) VALUES (?, ?, ?, ?, ?)";
      await _d1Service.query(sql, params: [
        announcement.id,
        announcement.title,
        announcement.content,
        announcement.targetRole,
        DateTime.now().toIso8601String()
      ]);
      return true;
    } catch (e) {
      debugPrint('Error creating announcement: $e');
      return false;
    }
  }

  void dispose() {
    _pollTimer?.cancel();
    _announcementController.close();
  }
}
