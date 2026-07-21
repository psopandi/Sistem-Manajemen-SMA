import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../network/d1_service.dart';

// ── Auth (eager — screen pertama)
import '../../features/auth/presentation/login_screen.dart';

// ── Dashboards (deferred — hanya load saat dibutuhkan)
import '../../features/system_admin/presentation/superadmin_dashboard_screen.dart' deferred as sa;
import '../../features/dashboard/headmaster_dashboard_screen.dart' deferred as ks;
import '../../features/academic_config/wakakur_dashboard_screen.dart' deferred as wk;
import '../../features/master_data/presentation/operator_dashboard_screen.dart' deferred as op;
import '../../features/finance/presentation/admin_finance_dashboard_screen.dart' deferred as ak;
import '../../features/teacher/presentation/teacher_dashboard_screen.dart' deferred as gm;
import '../../features/teacher/presentation/bimbel_dashboard_screen.dart' deferred as gb;
import '../../features/parent/presentation/parent_dashboard_screen.dart' deferred as ot;

// ── Shared Tools (deferred)
import '../../features/shared_tools/quran_digital/quran_screen.dart' deferred as qs;
import '../../features/shared_tools/quran_digital/surah_detail_screen.dart' deferred as sd;
import '../../features/shared_tools/ai_assistant/ai_chat_screen.dart' deferred as ai;

// ── Announcement (deferred)
import '../../features/parent/presentation/parent_announcement_screen.dart' deferred as ann;

class AppRoutes {
  AppRoutes._();

  static const String login          = '/login';
  static const String superadmin     = '/superadmin';
  static const String kepala         = '/kepala-sekolah';
  static const String wakakur        = '/wakakur';
  static const String operator_      = '/operator';
  static const String keuangan       = '/keuangan';
  static const String guru           = '/guru';
  static const String guruWaliKelas  = '/guru/wali-kelas';
  static const String bimbel         = '/bimbel';
  static const String orangTua       = '/orang-tua';
  static const String quran          = '/quran';
  static const String quranDetail    = '/quran/:surahNumber';
  static const String aiGuru         = '/ai-guru';
  static const String aiBelajar      = '/ai-belajar';
  static const String announcementParent = '/announcement/parent';

  static String dashboardForRole(String role, {bool isWaliKelas = false}) {
    switch (role.toLowerCase()) {
      // ── Kode panjang (nama lengkap) ──────────────────────
      case 'superadmin':
      case 'super admin':
        return superadmin;

      case 'kepala':
      case 'kepala_sekolah':
        return kepala;

      case 'wakakur':
      case 'wakil_kurikulum':
        return wakakur;

      case 'operator':
      case 'operator_data':
        return operator_;

      case 'keuangan':
      case 'admin_keuangan':
        return keuangan;

      case 'guru':
      case 'guru_mapel':
        return isWaliKelas ? guruWaliKelas : guru;

      case 'bimbel':
      case 'guru_bimbel':
        return bimbel;

      case 'orang_tua':
      case 'parent':
        return orangTua;

      // ── Kode singkat dari database (SA, KS, WK, dst) ─────
      case 'sa': return superadmin;   // Super Admin
      case 'ks': return kepala;       // Kepala Sekolah
      case 'wk': return wakakur;      // Wakil Kepala
      case 'op': return operator_;    // Operator
      case 'ak': return keuangan;     // Admin Keuangan
      case 'gm': return isWaliKelas ? guruWaliKelas : guru; // Guru Mapel
      case 'gb': return bimbel;       // Guru Bimbel/Bimbel
      case 'ot': return orangTua;     // Orang Tua

      default:   return login;
    }
  }
}

/// Helper widget untuk menampilkan loading spinner saat library deferred di-load
class _DeferredWidget extends StatefulWidget {
  final Future<void> Function() load;
  final Widget Function() builder;
  const _DeferredWidget({required this.load, required this.builder});

  @override
  State<_DeferredWidget> createState() => _DeferredWidgetState();
}

class _DeferredWidgetState extends State<_DeferredWidget> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    widget.load().then((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return widget.builder();
  }
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.login,
  debugLogDiagnostics: kDebugMode,
  redirect: (BuildContext context, GoRouterState state) {
    final isLoggedIn = D1Service().isLoggedIn;
    final isLoginRoute = state.matchedLocation == AppRoutes.login;

    if (!isLoggedIn && !isLoginRoute) {
      return AppRoutes.login;
    }
    if (isLoggedIn && isLoginRoute) {
      return AppRoutes.dashboardForRole('superadmin');
    }
    return null;
  },
  routes: [
    GoRoute(path: AppRoutes.login,      builder: (context, state) => const LoginScreen()),
    GoRoute(path: AppRoutes.superadmin, builder: (context, state) => _DeferredWidget(
      load: sa.loadLibrary,
      builder: () => sa.SuperadminDashboardScreen(),
    )),
    GoRoute(path: AppRoutes.kepala,     builder: (context, state) => _DeferredWidget(
      load: ks.loadLibrary,
      builder: () => ks.HeadmasterDashboardScreen(),
    )),
    GoRoute(path: AppRoutes.wakakur,    builder: (context, state) => _DeferredWidget(
      load: wk.loadLibrary,
      builder: () => wk.WakakurDashboardScreen(),
    )),
    GoRoute(path: AppRoutes.operator_,  builder: (context, state) => _DeferredWidget(
      load: op.loadLibrary,
      builder: () => op.OperatorDashboardScreen(),
    )),
    GoRoute(path: AppRoutes.keuangan,   builder: (context, state) => _DeferredWidget(
      load: ak.loadLibrary,
      builder: () => ak.AdminFinanceDashboardScreen(),
    )),
    GoRoute(path: AppRoutes.guru,       builder: (context, state) => _DeferredWidget(
      load: gm.loadLibrary,
      builder: () => gm.TeacherDashboardScreen(isWaliKelas: false),
    )),
    GoRoute(path: AppRoutes.guruWaliKelas, builder: (context, state) => _DeferredWidget(
      load: gm.loadLibrary,
      builder: () => gm.TeacherDashboardScreen(isWaliKelas: true),
    )),
    GoRoute(path: AppRoutes.bimbel,     builder: (context, state) => _DeferredWidget(
      load: gb.loadLibrary,
      builder: () => gb.BimbelDashboardScreen(),
    )),
    GoRoute(path: AppRoutes.orangTua,   builder: (context, state) => _DeferredWidget(
      load: ot.loadLibrary,
      builder: () => ot.ParentDashboardScreen(),
    )),
    GoRoute(
      path: AppRoutes.quran,
      builder: (context, state) => _DeferredWidget(
        load: qs.loadLibrary,
        builder: () => qs.QuranDigitalScreen(),
      ),
      routes: [
        GoRoute(
          path: ':surahNumber',
          builder: (context, state) {
            final surahNumberStr = state.pathParameters['surahNumber'] ?? '1';
            final surahNumber = int.tryParse(surahNumberStr) ?? 1;
            final extra = state.extra as Map<String, dynamic>?;
            final surahName = extra?['surahName'] as String? ?? 'Al-Fatihah';
            return _DeferredWidget(
              load: sd.loadLibrary,
              builder: () => sd.SurahDetailScreen(surahNumber: surahNumber, surahName: surahName),
            );
          },
        ),
      ],
    ),
    GoRoute(path: AppRoutes.aiGuru,    builder: (context, state) => _DeferredWidget(
      load: ai.loadLibrary,
      builder: () => ai.AIChatScreen(assistantName: 'Sahabat Guru', themeColor: Colors.indigo.shade700),
    )),
    GoRoute(path: AppRoutes.aiBelajar, builder: (context, state) => _DeferredWidget(
      load: ai.loadLibrary,
      builder: () => ai.AIChatScreen(assistantName: 'Sahabat Belajar', themeColor: Colors.indigo),
    )),
    GoRoute(path: AppRoutes.announcementParent, builder: (context, state) => _DeferredWidget(
      load: ann.loadLibrary,
      builder: () => ann.ParentAnnouncementScreen(),
    )),
  ],
);
