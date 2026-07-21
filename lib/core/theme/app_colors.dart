import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Base ─────────────────────────────────
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF050100);
  static const Color textDark = Color(0xFF050100);
  static const Color textGrey = Color(0xFF64748B);
  static const Color surfaceBg = Color(0xFFF8FAFC);
  static const Color yellow = Color(0xFFFFFF00);

  // ── Blue shades per role ─────────────────
  static const Color blueSA = Color(0xFF1A237E);    // Indigo 900 → SA
  static const Color blueKS = Color(0xFF0D47A1);    // Blue 800  → KS
  static const Color blueWK = Color(0xFF1565C0);    // Blue 700  → WK
  static const Color blueAK = Color(0xFF1E88E5);    // Blue 600  → AK
  static const Color blueGM = Color(0xFF2196F3);    // Blue 500  → GM
  static const Color blueGB = Color(0xFF42A5F5);    // Blue 400  → GB
  static const Color blueOT = Color(0xFF1976D2);    // Blue 700  → OT

  static const Color blueLight = Color(0xFFBBDEFB);
  static const Color blueVeryLight = Color(0xFFE3F2FD);

  /// Ambil warna aksen berdasarkan role code
  static Color forRole(String roleCode) {
    switch (roleCode.toUpperCase()) {
      case 'SA': return blueSA;
      case 'KS': return blueKS;
      case 'WK': return blueWK;
      case 'AK': return blueAK;
      case 'GM': return blueGM;
      case 'GB': return blueGB;
      case 'OT': return blueOT;
      default:   return blueWK;
    }
  }
}
