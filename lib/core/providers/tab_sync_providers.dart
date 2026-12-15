import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lightweight version counters used to notify Beranda & sibling tabs
/// to silently refresh after mutations (check-in/out, ticket update, leave submit,
/// bill payment, package request) without ever recreating GoRouter or resetting tabs.
final teknisiDataVersionProvider = StateProvider<int>((ref) => 0);
final pelangganDataVersionProvider = StateProvider<int>((ref) => 0);
