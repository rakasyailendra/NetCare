import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../auth/providers/auth_provider.dart';

/// Shared search query controlled by the top header bar in AdminShellScreen.
final adminSearchQueryProvider = StateProvider<String>((ref) => '');

/// Live dashboard summary & sidebar badge counts, auto-refreshed every 30s.
class AdminSummaryNotifier extends StateNotifier<AsyncValue<DashboardSummaryModel>> {
  final Dio _dio;
  final bool _enabled;
  Timer? _timer;

  AdminSummaryNotifier(this._dio, this._enabled) : super(const AsyncValue.loading()) {
    if (_enabled) {
      refresh();
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh(silent: true));
    } else {
      state = const AsyncValue.data(DashboardSummaryModel());
    }
  }

  Future<void> refresh({bool silent = false}) async {
    if (!_enabled) return;
    if (!silent && !state.hasValue) {
      state = const AsyncValue.loading();
    }
    try {
      final res = await _dio.get('/dashboard/summary');
      final data = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        state = AsyncValue.data(DashboardSummaryModel.fromJson(data));
      }
    } catch (e, st) {
      if (mounted && !silent) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final adminSummaryProvider =
    StateNotifierProvider<AdminSummaryNotifier, AsyncValue<DashboardSummaryModel>>((ref) {
  final auth = ref.watch(authProvider);
  final enabled = auth.isAuthenticated && (auth.user?.isAdmin ?? false);
  return AdminSummaryNotifier(ref.watch(dioProvider), enabled);
});
