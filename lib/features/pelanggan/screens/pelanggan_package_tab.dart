import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class PelangganPackageTab extends ConsumerStatefulWidget {
  const PelangganPackageTab({super.key});

  @override
  ConsumerState<PelangganPackageTab> createState() => _PelangganPackageTabState();
}

class _PelangganPackageTabState extends ConsumerState<PelangganPackageTab> {
  bool _loading = true;
  List<PaketModel> _packages = [];
  List<PackageRequestModel> _requests = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final dio = ref.read(dioProvider);
      final res = await Future.wait([
        dio.get('/packages'),
        dio.get('/package-requests'),
      ]);
      if (!silent) {
        await ref.read(authProvider.notifier).refreshMe();
      }
      if (mounted) {
        setState(() {
          _packages = (res[0].data['data'] as List? ?? [])
              .map((e) => PaketModel.fromJson(e as Map<String, dynamic>))
              .toList();
          _requests = (res[1].data['data'] as List? ?? [])
              .map((e) => PackageRequestModel.fromJson(e as Map<String, dynamic>))
              .toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(extractApiError(e))));
        }
      }
    }
  }

  Future<void> _openRequestDialog(PaketModel pkg, PaketModel? current) async {
    final catatanCtrl = TextEditingController();
    bool submitting = false;

    final isUpgrade = current != null && pkg.harga > current.harga;
    final labelAction = current == null
        ? 'Pasang Baru'
        : (isUpgrade ? 'Upgrade Paket' : 'Ubah Paket');

    try {
      await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WayconetDialogHeader(
                    title: '$labelAction ke ${pkg.namaPaket}',
                    subtitle: 'Kecepatan ${pkg.kecepatanMbps} Mbps · ${formatRupiah(pkg.harga)}/bulan',
                    icon: LucideIcons.router,
                    onClose: submitting ? null : () => Navigator.pop(ctx),
                  ),
                  if (current != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Paket saat ini: ${current.namaPaket} (${formatRupiah(current.harga)}/bln)',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: catatanCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Pengajuan (Opsional)',
                      hintText: 'Contoh: Jadwal kunjungan teknisi sore hari atau kebutuhan WFH...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Pengajuan akan masuk ke Admin Operasional untuk disetujui dan dijadwalkan instalasi oleh teknisi.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textTertiary, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: submitting ? null : () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: submitting
                            ? null
                            : () async {
                                setDlg(() => submitting = true);
                                try {
                                  final res = await ref.read(dioProvider).post(
                                    '/package-requests',
                                    data: {
                                      'id_paket_baru': pkg.id,
                                      if (catatanCtrl.text.trim().isNotEmpty)
                                        'catatan': catatanCtrl.text.trim(),
                                    },
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppColors.success,
                                        content: Text(
                                          res.data['message']?.toString() ?? 'Pengajuan paket terkirim!',
                                        ),
                                      ),
                                    );
                                  }
                                  ref.read(pelangganDataVersionProvider.notifier).state++;
                                  await _loadData();
                                } catch (e) {
                                  setDlg(() => submitting = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppColors.danger,
                                        content: Text(extractApiError(e)),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: Text(submitting ? 'Mengirim...' : 'Kirim Pengajuan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      );
    } finally {
      catatanCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(pelangganDataVersionProvider, (prev, next) {
      if (prev != null && prev != next && mounted) {
        _loadData(silent: true);
      }
    });
    final pelanggan = ref.watch(authProvider).user?.pelanggan;
    final currentPkg = pelanggan?.paket;
    final hasPending = _requests.any((r) => r.status == 'menunggu');

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Active Package Hero
          WayconetCard(
            padding: const EdgeInsets.all(18),
            color: AppColors.bgSelected,
            borderColor: AppColors.actionPrimary.withValues(alpha: 0.3),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.actionPrimary,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(LucideIcons.gauge, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Paket Aktif Anda Saat Ini',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currentPkg?.namaPaket ?? '-',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                      Text(
                        '${currentPkg?.kecepatanMbps ?? 0} Mbps · ${formatRupiah(currentPkg?.harga ?? 0)}/bulan',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.actionPrimary, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (pelanggan != null) StatusBadge(label: pelanggan.statusLangganan),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            'Pilihan Paket Internet Wayconet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Ajukan upgrade atau perubahan paket — langsung terhubung ke Admin & penjadwalan Teknisi.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const WayconetSkeletonList(itemCount: 3, itemHeight: 84)
          else
            ..._packages.map((pkg) {
              final isCurrent = currentPkg?.id == pkg.id;
              final isUpgrade = currentPkg != null && pkg.harga > currentPkg.harga;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WayconetCard(
                  padding: const EdgeInsets.all(16),
                  interactive: !isCurrent,
                  borderColor: isCurrent ? AppColors.actionPrimary : AppColors.borderDefault,
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isCurrent ? AppColors.actionPrimarySubtle : AppColors.bgMuted,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${pkg.kecepatanMbps}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: isCurrent ? AppColors.actionPrimary : AppColors.textPrimary,
                                fontFeatures: AppTextStyles.tabularFeatures,
                              ),
                            ),
                            const Text('Mbps', style: TextStyle(fontSize: 9.5, color: AppColors.textTertiary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    pkg.namaPaket,
                                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isCurrent) ...[
                                  const SizedBox(width: 8),
                                  const StatusBadge(label: 'Aktif', semanticKey: 'aktif', showDot: false),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${formatRupiah(pkg.harga)} / bulan · Unlimited Fiber',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!isCurrent)
                        ElevatedButton(
                          onPressed: hasPending ? null : () => _openRequestDialog(pkg, currentPkg),
                          child: Text(isUpgrade ? 'Upgrade' : 'Pilih'),
                        ),
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: 20),
          const Text(
            'Riwayat Pengajuan Paket',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (!_loading && _requests.isEmpty)
            const WayconetCard(child: EmptyStateView(icon: LucideIcons.router, message: 'Belum ada pengajuan perubahan paket.'))
          else
            ..._requests.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WayconetCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(label: r.tipe, semanticKey: 'izin', showDot: false),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${r.paketLama?.namaPaket ?? "-"} → ${r.paketBaru?.namaPaket ?? "-"}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                            ),
                          ),
                          StatusBadge(label: r.status),
                        ],
                      ),
                      if (r.catatan != null && r.catatan!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(r.catatan!, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                      ],
                      if (r.nomorTiketInstalasi != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.successBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Tiket Instalasi dibuat otomatis: ${r.nomorTiketInstalasi}',
                            style: const TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                      if (r.alasanPenolakan != null && r.alasanPenolakan!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Ditolak: ${r.alasanPenolakan}',
                            style: const TextStyle(fontSize: 12, color: AppColors.danger),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        formatDateTime(r.createdAt),
                        style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
