import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/screens/admin_attendance_dashboard_page.dart';
import '../../features/admin/screens/admin_forbidden_page.dart';
import '../../features/admin/screens/admin_home_page.dart';
import '../../features/admin/screens/admin_leave_recap_page.dart';
import '../../features/admin/screens/admin_operational_report_page.dart';
import '../../features/admin/screens/admin_package_requests_page.dart';
import '../../features/admin/screens/admin_schedule_page.dart';
import '../../features/admin/screens/admin_shell_screen.dart';
import '../../features/admin/screens/admin_ticket_assign_page.dart';
import '../../features/admin/screens/admin_verification_page.dart';
import '../../features/admin/screens/superadmin_finance_report_page.dart';
import '../../features/admin/screens/superadmin_regional_analysis_page.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/pelanggan/screens/pelanggan_shell_screen.dart';
import '../../features/teknisi/screens/teknisi_shell_screen.dart';
import '../theme/app_design_tokens.dart';

String _homeRouteForRole(String role) {
  switch (role) {
    case 'teknisi':
      return '/teknisi';
    case 'pelanggan':
      return '/pelanggan';
    case 'admin_operasional':
    case 'superadmin':
      return '/admin/dashboard';
    default:
      return '/login';
  }
}

CustomTransitionPage<void> _smoothPage(
  GoRouterState state,
  Widget child, {
  bool withSlide = false,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppMotion.fast,
    reverseTransitionDuration: AppMotion.fast,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.standard,
      );
      if (!withSlide) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.012),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _RouterAuthRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterAuthRefreshNotifier();

  // Only re-evaluate routes when authentication/role transitions actually happen.
  // Regular profile refreshes (refreshMe) must NOT recreate GoRouter or reset tabs.
  ref.listen<AuthState>(authProvider, (prev, next) {
    final initChanged = prev?.isInitialized != next.isInitialized;
    final authChanged = prev?.isAuthenticated != next.isAuthenticated;
    final roleChanged = prev?.user?.role != next.user?.role;
    final userIdChanged = prev?.user?.id != next.user?.id;
    if (initChanged || authChanged || roleChanged || userIdChanged) {
      refreshNotifier.trigger();
    }
  });

  final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      if (!auth.isInitialized) return null;

      final loc = state.matchedLocation;
      final isLoginPage = loc == '/login';

      if (!auth.isAuthenticated) {
        return isLoginPage ? null : '/login';
      }

      final user = auth.user!;
      final home = _homeRouteForRole(user.role);

      if (isLoginPage) return home;

      // Strict Role Guards
      if (loc.startsWith('/teknisi') && !user.isTeknisi) return home;
      if (loc.startsWith('/pelanggan') && !user.isPelanggan) return home;
      if (loc.startsWith('/admin') && !user.isAdmin) return home;

      // Note: /admin/finance and /admin/regional render the Figma 403 Forbidden screen
      // for Admin Operasional (and log the 403 attempt via backend RBAC middleware).
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _smoothPage(state, const LoginScreen()),
      ),
      GoRoute(
        path: '/teknisi',
        pageBuilder: (context, state) =>
            _smoothPage(state, const TeknisiShellScreen()),
      ),
      GoRoute(
        path: '/pelanggan',
        pageBuilder: (context, state) =>
            _smoothPage(state, const PelangganShellScreen()),
      ),
      ShellRoute(
        builder: (context, state, child) => AdminShellScreen(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/admin/dashboard',
            pageBuilder: (context, state) =>
                _smoothPage(state, const AdminHomePage(), withSlide: true),
          ),
          GoRoute(
            path: '/admin/attendance',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminAttendanceDashboardPage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/verification',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminVerificationPage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/schedules',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminSchedulePage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/leaves',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminLeaveRecapPage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/tickets',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminTicketAssignPage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/package-requests',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminPackageRequestsPage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/operational',
            pageBuilder: (context, state) => _smoothPage(
              state,
              const AdminOperationalReportPage(),
              withSlide: true,
            ),
          ),
          GoRoute(
            path: '/admin/finance',
            pageBuilder: (context, state) {
              final isSuper = ref.read(authProvider).user?.isSuperadmin ?? false;
              if (!isSuper) {
                return _smoothPage(
                  state,
                  const AdminForbiddenPage(
                    pageName: 'Laporan Keuangan',
                    apiProbePath: '/reports/finance',
                  ),
                  withSlide: true,
                );
              }
              return _smoothPage(
                state,
                const SuperadminFinanceReportPage(),
                withSlide: true,
              );
            },
          ),
          GoRoute(
            path: '/admin/regional',
            pageBuilder: (context, state) {
              final isSuper = ref.read(authProvider).user?.isSuperadmin ?? false;
              if (!isSuper) {
                return _smoothPage(
                  state,
                  const AdminForbiddenPage(
                    pageName: 'Analisis per Daerah',
                    apiProbePath: '/reports/regional',
                  ),
                  withSlide: true,
                );
              }
              return _smoothPage(
                state,
                const SuperadminRegionalAnalysisPage(),
                withSlide: true,
              );
            },
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });

  return router;
});
