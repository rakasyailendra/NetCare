import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/utils/file_downloader.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_providers.dart';

/// Beranda (Operational Overview Dashboard).
class AdminHomePage extends ConsumerStatefulWidget {
  const AdminHomePage({super.key});

  @override
  ConsumerState<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends ConsumerState<AdminHomePage> {
  bool _exporting = false;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Future<void> _downloadSummary() async {
    setState(() => _exporting = true);
    try {
      final res = await ref.read(dioProvider).get<List<int>>(
            '/dashboard/summary/export',
            options: Options(responseType: ResponseType.bytes),
          );
      final bytes = Uint8List.fromList(res.data ?? <int>[]);
      final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final msg = await downloadExportFile(
        bytes: bytes,
        filename: 'ringkasan-operasional-$dateStr.pdf',
        mimeType: 'application/pdf',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.success, content: Text(msg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(extractApiError(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final summaryAsync = ref.watch(adminSummaryProvider);
    final summary = summaryAsync.valueOrNull ?? const DashboardSummaryModel();

    String fullDate;
    String monthName;
    try {
      fullDate = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now());
      monthName = DateFormat('MMMM', 'id_ID').format(DateTime.now());
    } catch (_) {
      fullDate = DateFormat('dd MMMM yyyy').format(DateTime.now());
      monthName = DateFormat('MMMM').format(DateTime.now());
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(adminSummaryProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: '${_greeting()}, ${user?.firstName ?? 'Admin'}',
            subtitle: 'Ringkasan operasional $fullDate.',
            trailing: OutlinedButton.icon(
              onPressed: _exporting ? null : _downloadSummary,
              icon: _exporting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.download, size: 15),
              label: const Text('Unduh ringkasan'),
            ),
          ),
          const SizedBox(height: 22),
          if (summaryAsync.isLoading && !summaryAsync.hasValue) ...[
            const WayconetSkeletonGrid(count: 2),
            const SizedBox(height: 18),
            const WayconetSkeletonList(itemCount: 3, itemHeight: 92),
          ] else ...[
            // Top 2 KPI Cards
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 680;
                final card1 = _buildAttendanceKpiCard(summary);
                final card2 = user?.isSuperadmin == true
                    ? _buildPaymentKpiCard(summary, monthName)
                    : _buildTicketKpiCard(summary, monthName);

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: card1),
                      const SizedBox(width: 16),
                      Expanded(child: card2),
                    ],
                  );
                }
                return Column(
                  children: [
                    card1,
                    const SizedBox(height: 14),
                    card2,
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // Bottom 2-column Row: Kehadiran hari ini (62%) + Perlu tindakan (38%)
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 820;
                final leftCard = _buildAttendanceBreakdownCard(summary);
                final rightCard = _buildActionRequiredCard(context, summary);

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 62, child: leftCard),
                      const SizedBox(width: 16),
                      Expanded(flex: 38, child: rightCard),
                    ],
                  );
                }
                return Column(
                  children: [
                    leftCard,
                    const SizedBox(height: 16),
                    rightCard,
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAttendanceKpiCard(DashboardSummaryModel s) {
    final ratio =
        s.totalTeknisi > 0 ? (s.teknisiHadir / s.totalTeknisi).clamp(0.0, 1.0) : 0.0;
    return WayconetCard(
      padding: const EdgeInsets.all(20),
      interactive: true,
      onTap: () => context.go('/admin/attendance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Teknisi hadir',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.16),
                  ),
                ),
                child: const Icon(
                  LucideIcons.users,
                  size: 16,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${s.teknisiHadir}',
                style: AppTextStyles.kpiValue.copyWith(fontSize: 30),
              ),
              const SizedBox(width: 5),
              Text(
                '/ ${s.totalTeknisi}',
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w500,
                  fontFeatures: AppTextStyles.tabularFeatures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: AppColors.bgMuted,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.successDot),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${s.persenHadir}% · ${s.tidakHadir} tidak hadir',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w500,
                  fontFeatures: AppTextStyles.tabularFeatures,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentKpiCard(DashboardSummaryModel s, String monthName) {
    final masuk = s.pembayaranMasuk ?? 0;
    final tagihan = s.totalTagihanBulanIni ?? 0;
    final persen = s.persenPembayaran ?? 0;
    final ratio = tagihan > 0 ? (masuk / tagihan).clamp(0.0, 1.0) : 0.0;
    return WayconetCard(
      padding: const EdgeInsets.all(20),
      interactive: true,
      onTap: () => context.go('/admin/finance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pembayaran masuk $monthName',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.actionPrimarySubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.actionPrimary.withValues(alpha: 0.16),
                  ),
                ),
                child: const Icon(
                  LucideIcons.wallet,
                  size: 16,
                  color: AppColors.actionPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatRupiahCompact(masuk),
                  style: AppTextStyles.kpiValue.copyWith(fontSize: 30),
                ),
              ),
              const Icon(
                LucideIcons.arrowUpRight,
                size: 16,
                color: AppColors.textTertiary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: AppColors.bgMuted,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.actionPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$persen% dari ${formatRupiahCompact(tagihan)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w500,
                  fontFeatures: AppTextStyles.tabularFeatures,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTicketKpiCard(DashboardSummaryModel s, String monthName) {
    final aktif = s.tiketBaru + s.tiketDikerjakan;
    return WayconetCard(
      padding: const EdgeInsets.all(20),
      interactive: true,
      onTap: () => context.go('/admin/tickets'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tiket gangguan $monthName',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.infoBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.info.withValues(alpha: 0.16),
                  ),
                ),
                child: const Icon(
                  LucideIcons.ticket,
                  size: 16,
                  color: AppColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$aktif',
                style: AppTextStyles.kpiValue.copyWith(fontSize: 30),
              ),
              const SizedBox(width: 6),
              const Text(
                'aktif',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              const Icon(
                LucideIcons.arrowUpRight,
                size: 16,
                color: AppColors.textTertiary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '${s.tiketBaru} belum ditugaskan · ${s.tiketSelesaiBulanIni} selesai bulan ini',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w500,
              fontFeatures: AppTextStyles.tabularFeatures,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceBreakdownCard(DashboardSummaryModel s) {
    final total = s.totalTeknisi > 0 ? s.totalTeknisi : 1;
    final segments = [
      (label: 'Hadir', count: s.hadir, color: AppColors.successDot),
      (label: 'Izin', count: s.izin, color: AppColors.actionPrimary),
      (label: 'Sakit', count: s.sakit, color: AppColors.infoDot),
      (label: 'Alpha', count: s.alpha, color: AppColors.dangerDot),
      if (s.belumMulai > 0)
        (label: 'Belum mulai', count: s.belumMulai, color: AppColors.borderStrong),
    ];

    return WayconetCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kehadiran hari ini',
                      style: AppTextStyles.sectionTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${s.totalTeknisi} teknisi terjadwal',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textTertiary,
                        fontFeatures: AppTextStyles.tabularFeatures,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => context.go('/admin/attendance'),
                icon: const Text('Lihat rekap'),
                label: const Icon(LucideIcons.arrowRight, size: 14),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 18),

          // Multi-segment horizontal stacked bar
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: SizedBox(
              height: 10,
              child: Row(
                children: segments
                    .where((seg) => seg.count > 0)
                    .map(
                      (seg) => Expanded(
                        flex: seg.count,
                        child: Container(
                          margin: const EdgeInsets.only(right: 2),
                          color: seg.color,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Breakdown rows
          ...segments.map((seg) {
            final pct = ((seg.count / total) * 100).round();
            return Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: seg.color,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      seg.label,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${seg.count}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      fontFeatures: AppTextStyles.tabularFeatures,
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '$pct%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textTertiary,
                        fontFeatures: AppTextStyles.tabularFeatures,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildActionRequiredCard(
    BuildContext context,
    DashboardSummaryModel s,
  ) {
    return WayconetCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Perlu tindakan',
                  style: AppTextStyles.sectionTitle,
                ),
              ),
              Text('PRIORITAS', style: AppTextStyles.eyebrow),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          _ActionItemRow(
            icon: LucideIcons.mapPin,
            iconColor: AppColors.warning,
            iconBg: AppColors.warningBg,
            title: '${s.menungguVerifikasi} absensi menunggu verifikasi',
            subtitle: s.menungguTerlamaMenit > 0
                ? 'Terlama masuk ${s.menungguTerlamaMenit} menit lalu'
                : 'Semua absensi sudah diverifikasi',
            onTap: () => context.go('/admin/verification'),
          ),
          const SizedBox(height: 8),
          _ActionItemRow(
            icon: LucideIcons.triangleAlert,
            iconColor: AppColors.danger,
            iconBg: AppColors.dangerBg,
            title: '${s.lokasiPalsuCount} lokasi terindikasi palsu',
            subtitle: s.lokasiPalsuNama != null
                ? '${s.lokasiPalsuNama} · ${s.lokasiPalsuJam ?? '-'}'
                : 'Tidak ada indikasi fake GPS aktif',
            onTap: () => context.go('/admin/verification'),
          ),
          const SizedBox(height: 8),
          _ActionItemRow(
            icon: LucideIcons.fileText,
            iconColor: AppColors.actionPrimary,
            iconBg: AppColors.actionPrimarySubtle,
            title: '${s.pengajuanIzinCount} pengajuan izin',
            subtitle:
                '${s.pengajuanSakitCount} sakit, ${s.pengajuanIzinBiasaCount} izin',
            onTap: () => context.go('/admin/leaves'),
          ),
          const SizedBox(height: 8),
          _ActionItemRow(
            icon: LucideIcons.ticket,
            iconColor: AppColors.info,
            iconBg: AppColors.infoBg,
            title: '${s.tiketBelumDitugaskan} tiket belum ditugaskan',
            subtitle: s.tiketMelewatiRespons > 0
                ? '${s.tiketMelewatiRespons} menunggu > 30 menit'
                : 'Siap ditugaskan ke teknisi on-duty',
            onTap: () => context.go('/admin/tickets'),
          ),
        ],
      ),
    );
  }
}

class _ActionItemRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionItemRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WayconetHoverTile(
      onTap: onTap,
      showBorder: false,
      color: Colors.transparent,
      hoverColor: AppColors.bgSubtle,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: iconColor.withValues(alpha: 0.14)),
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    fontFeatures: AppTextStyles.tabularFeatures,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                    fontFeatures: AppTextStyles.tabularFeatures,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            LucideIcons.chevronRight,
            size: 16,
            color: AppColors.textDisabled,
          ),
        ],
      ),
    );
  }
}
