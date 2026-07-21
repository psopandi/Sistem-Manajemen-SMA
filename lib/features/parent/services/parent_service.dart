import '../../../core/network/d1_service.dart';
import 'package:flutter/foundation.dart';
import '../models/parent_models.dart';

class ParentService {
  final _d1Service = D1Service();

  // ── PROFIL ─────────────────────────────────────────────────
  Future<ParentChildProfile?> getParentDashboardProfile(String userId) async {
    try {
      final sql = """
        SELECT u.id, u.full_name as name, s.id as student_id, s.nis,
               s.name as student_name, c.name as class_name, c.id as class_id,
               t.name as teacher_name
        FROM users u
        JOIN parent_students ps ON u.id = ps.parent_user_id
        JOIN students s ON ps.student_id = s.id
        LEFT JOIN classes c ON s.class_id = c.id
        LEFT JOIN teachers t ON c.teacher_id = t.id
        WHERE u.id = ?
        LIMIT 1
      """;
      final results = await _d1Service.query(sql, params: [userId]);
      if (results.isNotEmpty && results.first['student_id'] != null) {
        return ParentChildProfile.fromMap(results.first);
      }
      return null;
    } catch (e) {
      debugPrint('Error getParentDashboardProfile: $e');
      return null;
    }
  }

  // ── ABSENSI ────────────────────────────────────────────────
  Future<ChildAttendanceSummary?> getChildAttendanceToday(String studentId) async {
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      final results = await _d1Service.query(
        "SELECT * FROM attendance WHERE student_id = ? AND date = ? LIMIT 1",
        params: [studentId, today]);
      if (results.isNotEmpty) {
        final d = results.first;
        return ChildAttendanceSummary(
          status: d['status']?.toString().toUpperCase() ?? 'HADIR',
          time:   '--:--', 
          date:   DateTime.parse(d['date']));
      }
      return null;
    } catch (e) { return null; }
  }

  // ── KEUANGAN ───────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getStudentFinances(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT * FROM pembayaran_spp 
        WHERE siswa_id = ? 
        ORDER BY tanggal_bayar DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  Future<List<Map<String, dynamic>>> getOtherFees(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT * FROM biaya_lainnya 
        WHERE siswa_id = ? 
        ORDER BY status ASC, tenggat_waktu DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  Future<double> getStudentSavings(String studentId) async {
    try {
      final results = await _d1Service.query("SELECT SUM(CASE WHEN jenis = 'setor' THEN jumlah ELSE -jumlah END) as total FROM tabungan WHERE siswa_id = ?", params: [studentId]);
      return (results.isNotEmpty ? (results.first['total'] ?? 0.0) : 0.0).toDouble();
    } catch (e) { return 0.0; }
  }

  Future<List<Map<String, dynamic>>> getStudentSavingsHistory(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT * FROM tabungan 
        WHERE siswa_id = ? 
        ORDER BY tanggal DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── NILAI ──────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getStudentGrades(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT sg.*, sub.name as mapel_nama
        FROM student_grades sg
        JOIN subjects sub ON sg.subject_id = sub.id
        WHERE sg.student_id = ?
        ORDER BY sg.id DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── RAPOR ──────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getStudentRapor(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT sg.*, sub.name as mapel_nama, sub.min_score as kkm,
               sem.nama as semester_name
        FROM student_grades sg
        JOIN subjects sub ON sg.subject_id = sub.id
        JOIN semesters sem ON sg.semester_id = sem.id
        WHERE sg.student_id = ?
        ORDER BY sem.nama, sub.name, sg.type
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── ABSENSI HISTORY ────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getStudentAttendanceHistory(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT date, status, notes FROM attendance
        WHERE student_id = ?
        ORDER BY date DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── JADWAL ─────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> fetchChildSchedule(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT ts.*, sub.name as subject_name, t.name as teacher_name,
               ts2.start_time, ts2.end_time,
               ts2.day
        FROM teaching_schedules ts
        JOIN students stu ON ts.class_id = stu.class_id
        JOIN subjects sub ON ts.subject_id = sub.id
        JOIN teachers t ON ts.teacher_id = t.id
        JOIN time_slots ts2 ON ts.time_slot_id = ts2.id
        WHERE stu.id = ?
        ORDER BY ts2.day, ts2.start_time
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── EXAM SCHEDULES ─────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getExamSchedules(String classLevel) async {
    try {
      final results = await _d1Service.query(
        "SELECT * FROM exam_schedules WHERE class_level = ? ORDER BY date_label ASC, session_name ASC",
        params: [classLevel],
      );
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── FISCAL INFO ────────────────────────────────────────────
  Future<List<String>> getFiscalMonths() async {
    try {
      final res = await _d1Service.query(
        "SELECT academic_start_month FROM system_settings WHERE id = 1 LIMIT 1");
      int start = res.isNotEmpty ? (res.first['academic_start_month'] ?? 7) : 7;
      const allMonths = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
          'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
      List<String> generated = [];
      for (int i = 0; i < 12; i++) {
        generated.add(allMonths[(start - 1 + i) % 12]);
      }
      return generated;
    } catch (e) { return []; }
  }

  // ── PENGUMUMAN ─────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getAnnouncements() async {
    try {
      final results = await _d1Service.query(
        "SELECT * FROM announcements WHERE target_role IN ('all','orang_tua') ORDER BY created_at DESC");
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── MATERI PELAJARAN ──────────────────────────────────────
  /// Ambil materi dari program bimbel anak — bisa ditampilkan ke orang tua
  Future<List<Map<String, dynamic>>> getChildMateri(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT bm.*, bp.nama as program_name,
               sub.name as subject_name, sub.id as subject_id
        FROM bimbel_materi bm
        JOIN bimbel_programs bp ON bm.program_id = bp.id
        JOIN bimbel_participants bpa ON bpa.program_id = bp.id
        LEFT JOIN subjects sub ON bp.nama = sub.name
        WHERE bpa.siswa_id = ? AND bpa.status = 'active'
          AND bm.type IN ('drive','youtube','link','arsip')
        ORDER BY bm.created_at DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint('Error getChildMateri: $e');
      return [];
    }
  }

  /// Ambil daftar tugas anak (dari tabel bimbel_materi type='cbt' atau tugas)
  Future<List<Map<String, dynamic>>> getChildTugas(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT bm.*, bp.nama as program_name,
               sub.name as subject_name, sub.id as subject_id
        FROM bimbel_materi bm
        JOIN bimbel_programs bp ON bm.program_id = bp.id
        JOIN bimbel_participants bpa ON bpa.program_id = bp.id
        LEFT JOIN subjects sub ON bp.nama = sub.name
        WHERE bpa.siswa_id = ? AND bpa.status = 'active'
          AND bm.type IN ('cbt','tugas')
        ORDER BY bm.created_at DESC
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint('Error getChildTugas: $e');
      return [];
    }
  }

  /// Ambil daftar mata pelajaran anak untuk filter
  Future<List<Map<String, dynamic>>> getChildSubjects(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT DISTINCT sub.id, sub.name, sub.kode
        FROM teaching_schedules ts
        JOIN students stu ON ts.class_id = stu.class_id
        JOIN subjects sub ON ts.subject_id = sub.id
        WHERE stu.id = ?
        ORDER BY sub.name
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  // ── BIMBEL ─────────────────────────────────────────────────
  /// Ambil program bimbel + info guru untuk anak
  Future<List<Map<String, dynamic>>> getStudentBimbelDetail(String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT bpa.program_id, bp.nama as program_name,
               t.name as teacher_name, bpa.status,
               COUNT(bs.id) as total_sessions
        FROM bimbel_participants bpa
        JOIN bimbel_programs bp ON bpa.program_id = bp.id
        LEFT JOIN teachers t ON bp.guru_id = t.id
        LEFT JOIN bimbel_sessions bs ON bs.program_id = bp.id
        WHERE bpa.siswa_id = ? AND bpa.status = 'active'
        GROUP BY bpa.program_id
      """, params: [studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) {
      debugPrint('Error getStudentBimbelDetail: $e');
      return [];
    }
  }

  /// Ambil sesi bimbel dalam suatu program
  Future<List<Map<String, dynamic>>> getBimbelSessions(String programId) async {
    try {
      final results = await _d1Service.query("""
        SELECT * FROM bimbel_sessions
        WHERE program_id = ?
        ORDER BY session_date DESC
      """, params: [programId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  /// Ambil nilai & absensi anak dalam suatu program
  Future<List<Map<String, dynamic>>> getBimbelProgress(
      String programId, String studentId) async {
    try {
      final results = await _d1Service.query("""
        SELECT bp.*, bs.topic, bs.session_date, bs.duration_minutes
        FROM bimbel_progress bp
        JOIN bimbel_sessions bs ON bp.session_id = bs.id
        WHERE bs.program_id = ? AND bp.student_id = ?
        ORDER BY bs.session_date DESC
      """, params: [programId, studentId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  /// Ambil materi dalam suatu program bimbel
  Future<List<Map<String, dynamic>>> getBimbelMateri(String programId) async {
    try {
      final results = await _d1Service.query("""
        SELECT * FROM bimbel_materi
        WHERE program_id = ?
        ORDER BY created_at DESC
      """, params: [programId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  Future<List<Map<String, dynamic>>> getBimbelMeetings(String programId) async {
    try {
      final sql = "SELECT * FROM bimbel_meetings WHERE program_id = ? ORDER BY CAST(meeting_number AS INTEGER) ASC";
      final results = await _d1Service.query(sql, params: [programId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

  Future<List<Map<String, dynamic>>> getBimbelQuestions(String programId) async {
    try {
      final sql = "SELECT * FROM bimbel_questions WHERE program_id = ? ORDER BY created_at ASC";
      final results = await _d1Service.query(sql, params: [programId]);
      return List<Map<String, dynamic>>.from(results);
    } catch (e) { return []; }
  }

}
