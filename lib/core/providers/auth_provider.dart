import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/d1_service.dart';
import '../providers/d1_provider.dart';
import '../../shared/models/app_user.dart';
import '../../features/monitoring/services/audit_service.dart';

class AuthState {
  final AppUser? user;
  final bool isLoading;
  final String? errorMessage;
  final String? token;

  AuthState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.token,
  });

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    AppUser? user,
    bool? isLoading,
    String? errorMessage,
    String? token,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage ?? this.errorMessage,
      token: token ?? this.token,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final D1Service _d1Service;
  final AuditService _auditService;

  AuthNotifier(this._d1Service, this._auditService) : super(AuthState(isLoading: false));

  Future<void> signIn(String identifier, String password) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final response = await _d1Service.login(identifier, password);
      
      if (response['success'] == true) {
        final user = AppUser.fromJson(response['user']);
        final token = response['token'] as String?;
        // Set JWT token untuk semua request berikutnya
        _d1Service.setToken(token);
        state = state.copyWith(
          user: user,
          token: token,
          isLoading: false,
          errorMessage: null,
        );
        _auditService.logActivity(
          action: 'LOGIN',
          domain: 'AUTH',
          userId: user.id,
          userName: user.fullName,
          roleCode: user.roleCode,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: response['message'] ?? "Login gagal",
        );
      }
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      );
    }
  }

  void signOut() {
    final userId = state.user?.id;
    final userName = state.user?.fullName;
    final role = state.user?.roleCode;
    _d1Service.clearToken();
    state = AuthState(user: null, isLoading: false, errorMessage: null);
    if (userId != null) {
      _auditService.logActivity(
        action: 'LOGOUT',
        domain: 'AUTH',
        userId: userId,
        userName: userName,
        roleCode: role,
      );
    }
  }

  /// Alias untuk signOut() — digunakan oleh dashboard screens
  void logout() => signOut();
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final d1Service = ref.watch(d1ServiceProvider);
  final auditService = ref.watch(auditServiceProvider);
  return AuthNotifier(d1Service, auditService);
});
