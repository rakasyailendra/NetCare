import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/app_config.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';

class AuthState {
  final bool isInitialized;
  final bool isLoading;
  final UserModel? user;
  final String? token;
  final String? error;

  const AuthState({
    this.isInitialized = false,
    this.isLoading = false,
    this.user,
    this.token,
    this.error,
  });

  bool get isAuthenticated => user != null && token != null && token!.isNotEmpty;

  AuthState copyWith({
    bool? isInitialized,
    bool? isLoading,
    UserModel? user,
    bool clearUser = false,
    String? token,
    bool clearToken = false,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      user: clearUser ? null : (user ?? this.user),
      token: clearToken ? null : (token ?? this.token),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final Dio _dio;

  AuthNotifier(this._dio) : super(const AuthState()) {
    restoreSession();
  }

  Future<void> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(kBaseUrlKey);
      if (savedUrl != null && savedUrl.isNotEmpty) {
        AppConfig.setBaseUrl(savedUrl);
      }

      final token = prefs.getString(kAuthTokenKey);
      if (token == null || token.isEmpty) {
        state = state.copyWith(isInitialized: true, clearUser: true, clearToken: true);
        return;
      }

      final response = await _dio.get('/auth/me');
      final userData = response.data['data'] as Map<String, dynamic>;
      state = state.copyWith(
        isInitialized: true,
        token: token,
        user: UserModel.fromJson(userData),
        clearError: true,
      );
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kAuthTokenKey);
      state = state.copyWith(isInitialized: true, clearUser: true, clearToken: true);
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    String? clientType,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final payload = <String, dynamic>{
        'email': email.trim(),
        'password': password,
      };
      if (clientType != null && clientType.isNotEmpty) {
        payload['client_type'] = clientType;
      }

      final response = await _dio.post('/auth/login', data: payload);
      final data = response.data['data'] as Map<String, dynamic>;
      final token = data['token'].toString();
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kAuthTokenKey, token);

      state = state.copyWith(
        isInitialized: true,
        isLoading: false,
        token: token,
        user: user,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: extractApiError(e),
      );
      return false;
    }
  }

  Future<void> refreshMe() async {
    if (!state.isAuthenticated) return;
    try {
      final response = await _dio.get('/auth/me');
      final userData = response.data['data'] as Map<String, dynamic>;
      state = state.copyWith(user: UserModel.fromJson(userData));
    } catch (_) {
      // ignore transient refresh failure
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {
      // always clear local session even if server unreachable
    } finally {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kAuthTokenKey);
      state = state.copyWith(
        isInitialized: true,
        isLoading: false,
        clearUser: true,
        clearToken: true,
        clearError: true,
      );
    }
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(dioProvider));
});
