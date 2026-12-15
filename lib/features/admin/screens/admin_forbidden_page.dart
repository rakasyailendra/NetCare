import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';

/// Halaman Khusus Superadmin (RBAC 403 Guard + Security Audit Log).
class AdminForbiddenPage extends ConsumerStatefulWidget {
  final String pageName;
  final String apiProbePath;

  const AdminForbiddenPage({
    super.key,
    required this.pageName,
    required this.apiProbePath,
  });

  @override
  ConsumerState<AdminForbiddenPage> createState() => _AdminForbiddenPageState();
}

class _AdminForbiddenPageState extends ConsumerState<AdminForbiddenPage> {
  bool _requesting = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    // Trigger server-side RBAC check so the 403 attempt is logged in audit_logs (KNF-04)
    _logForbiddenAttempt();
  }

  Future<void> _logForbiddenAttempt() async {
    try {
      await ref.read(dioProvider).get(widget.apiProbePath);
    } catch (_) {
      // Expected 403 Forbidden logged by RoleMiddleware
    }
  }

  Future<void> _requestAccess() async {
    setState(() => _requesting = true);
    try {
      final res = await ref.read(dioProvider).post(
        '/security/access-request',
        data: {'halaman': widget.pageName},
      );
      if (mounted) {
        setState(() {
          _requesting = false;
          _requested = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.actionPrimary,
            content: Text(
              res.data['message']?.toString() ??
                  'Permintaan akses dikirim ke Superadmin.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _requesting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(extractApiError(e)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 38),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.borderDefault),
              boxShadow: AppShadows.floating,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Icon(
                    LucideIcons.lock,
                    color: AppColors.warning,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 16),
                const StatusBadge(
                  label: 'Khusus Superadmin · 403',
                  semanticKey: 'waspada',
                  showDot: false,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Halaman ini khusus Superadmin',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.pageName} memuat tagihan dan pembayaran pelanggan. Akun Admin Operasional tidak memiliki akses ke halaman ini.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => context.go('/admin/dashboard'),
                      icon: const Icon(LucideIcons.chevronLeft, size: 15),
                      label: const Text('Kembali ke Beranda'),
                    ),
                    ElevatedButton.icon(
                      onPressed:
                          (_requesting || _requested) ? null : _requestAccess,
                      icon: Icon(
                        _requested ? LucideIcons.check : LucideIcons.send,
                        size: 15,
                      ),
                      label: Text(
                        _requested
                            ? 'Permintaan terkirim'
                            : 'Minta akses ke Superadmin',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const Divider(),
                const SizedBox(height: 14),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.shieldAlert,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Percobaan akses dicatat di log keamanan · Kode 403',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textTertiary,
                          fontFeatures: AppTextStyles.tabularFeatures,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
