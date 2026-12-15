import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../auth/providers/auth_provider.dart';

class NotificationsState {
  final bool loading;
  final int unreadCount;
  final List<AppNotificationModel> items;

  const NotificationsState({
    this.loading = false,
    this.unreadCount = 0,
    this.items = const [],
  });

  NotificationsState copyWith({
    bool? loading,
    int? unreadCount,
    List<AppNotificationModel>? items,
  }) {
    return NotificationsState(
      loading: loading ?? this.loading,
      unreadCount: unreadCount ?? this.unreadCount,
      items: items ?? this.items,
    );
  }
}

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  final Dio _dio;
  final bool _enabled;
  Timer? _timer;

  NotificationsNotifier(this._dio, this._enabled) : super(const NotificationsState()) {
    if (_enabled) {
      refresh();
      _timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh(silent: true));
    }
  }

  Future<void> refresh({bool silent = false}) async {
    if (!_enabled) return;
    if (!silent) state = state.copyWith(loading: true);
    try {
      final res = await _dio.get('/notifications');
      final unread = (res.data['unread_count'] as num?)?.toInt() ?? 0;
      final list = (res.data['data'] as List? ?? [])
          .map((e) => AppNotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted) {
        state = state.copyWith(loading: false, unreadCount: unread, items: list);
      }
    } catch (_) {
      if (mounted && !silent) state = state.copyWith(loading: false);
    }
  }

  Future<void> markRead(int id) async {
    try {
      await _dio.patch('/notifications/$id/read');
      await refresh(silent: true);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    try {
      await _dio.patch('/notifications/read-all');
      await refresh(silent: true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
  final isAuthenticated = ref.watch(authProvider.select((s) => s.isAuthenticated));
  return NotificationsNotifier(ref.watch(dioProvider), isAuthenticated);
});
