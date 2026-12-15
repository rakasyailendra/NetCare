import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/admin_providers.dart';

class AdminPackageRequestsPage extends ConsumerStatefulWidget {
  const AdminPackageRequestsPage({super.key});

  @override
  ConsumerState<AdminPackageRequestsPage> createState() =>
      _AdminPackageRequestsPageState();
}

class _AdminPackageRequestsPageState
    extends ConsumerState<AdminPackageRequestsPage> {
  String _statusTab = 'menunggu';
  bool _loading = true;
  List<PackageRequestModel> _requests = [];
  Map<String, int> _counts = {
    'menunggu': 0,
    'disetujui': 0,
    'ditolak': 0,
    'total': 0,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(dioProvider).get(
            '/package-requests',
            queryParameters: _statusTab.isEmpty ? null : {'status': _statusTab},
          );
      final body = res.data as Map<String, dynamic>;
      final countsMap = body['counts'] as Map<String, dynamic>? ?? {};
      final list = (body['data'] as List? ?? [])
          .map((e) => PackageRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();

      if (mounted) {
        setState(() {
          _requests = list;
          _counts = {
            'menunggu': (countsMap['menunggu'] as num?)?.toInt() ?? 0,
            'disetujui': (countsMap['disetujui'] as num?)?.toInt() ?? 0,
            'ditolak': (countsMap['ditolak'] as num?)?.toInt() ?? 0,
            'total': (countsMap['total'] as num?)?.toInt() ?? 0,
          };
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
    }
  }

  Future<void> _openApproveDialog(PackageRequestModel req) async {
    bool buatTiket = true;
    bool buatTagihan = true;
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(22, 20, 14, 0),
          contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          title: WayconetDialogHeader(
            title: 'Setujui Pengajuan',
            subtitle: req.namaPelanggan,
            icon: LucideIcons.circleCheck,
            iconColor: AppColors.success,
            iconBg: AppColors.successBg,
            onClose: busy ? null : () => Navigator.pop(ctx),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.actionPrimarySubtle,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: AppColors.actionPrimary.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.router,
                        size: 16,
                        color: AppColors.actionPrimary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${req.paketLama?.namaPaket ?? "-"} → ${req.paketBaru?.namaPaket ?? "-"} (${formatRupiah(req.paketBaru?.harga ?? 0)}/bln)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.actionPrimaryText,
                            fontFeatures: AppTextStyles.tabularFeatures,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: buatTiket,
                  onChanged: (v) => setDlg(() => buatTiket = v ?? true),
                  title: const Text(
                    'Otomatis buat Tiket Instalasi',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text(
                    'Agar segera bisa ditugaskan ke teknisi on-duty',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: buatTagihan,
                  onChanged: (v) => setDlg(() => buatTagihan = v ?? true),
                  title: const Text(
                    'Sesuaikan / Terbitkan Tagihan Paket Baru',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text(
                    'Pelanggan langsung dapat membayar sesuai tarif baru',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ref
                            .read(dioProvider)
                            .patch('/package-requests/${req.id}', data: {
                          'status': 'disetujui',
                          'buat_tiket': buatTiket,
                          'buat_tagihan': buatTagihan,
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.success,
                              content: Text(
                                'Pengajuan disetujui! Paket pelanggan, tiket instalasi & notifikasi diperbarui.',
                              ),
                            ),
                          );
                        }
                        await _loadData();
                        ref
                            .read(adminSummaryProvider.notifier)
                            .refresh(silent: true);
                      } catch (e) {
                        setDlg(() => busy = false);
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
              icon: const Icon(LucideIcons.check, size: 15),
              label: Text(busy ? 'Memproses...' : 'Setujui Pengajuan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRejectDialog(PackageRequestModel req) async {
    final reasonCtrl = TextEditingController();
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(22, 20, 14, 0),
          contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          title: WayconetDialogHeader(
            title: 'Tolak Pengajuan',
            subtitle: req.namaPelanggan,
            icon: LucideIcons.circleX,
            iconColor: AppColors.danger,
            iconBg: AppColors.dangerBg,
            onClose: busy ? null : () => Navigator.pop(ctx),
          ),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Alasan Penolakan (Wajib)',
                hintText:
                    'Contoh: Masih ada tunggakan tagihan bulan lalu yang belum lunas.',
              ),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: busy
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppColors.danger,
                            content: Text('Alasan penolakan wajib diisi.'),
                          ),
                        );
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await ref
                            .read(dioProvider)
                            .patch('/package-requests/${req.id}', data: {
                          'status': 'ditolak',
                          'alasan_penolakan': reasonCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.warning,
                              content: Text(
                                'Pengajuan paket ditolak & pelanggan diberi notifikasi.',
                              ),
                            ),
                          );
                        }
                        await _loadData();
                        ref
                            .read(adminSummaryProvider.notifier)
                            .refresh(silent: true);
                      } catch (e) {
                        setDlg(() => busy = false);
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
              child: Text(busy ? 'Memproses...' : 'Tolak'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreateBillDialog() async {
    List<CustomerOptionModel> customers = [];
    try {
      final res = await ref.read(dioProvider).get('/customers');
      customers = (res.data['data'] as List? ?? [])
          .map((e) => CustomerOptionModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
      return;
    }
    if (customers.isEmpty || !mounted) return;

    int selectedCustomerId = customers.first.id;
    final nextMonth =
        DateTime(DateTime.now().year, DateTime.now().month + 1, 10);
    final periodeCtrl =
        TextEditingController(text: DateFormat('yyyy-MM').format(nextMonth));
    final jatuhTempoCtrl =
        TextEditingController(text: DateFormat('yyyy-MM-dd').format(nextMonth));
    final jumlahCtrl = TextEditingController();
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(22, 20, 14, 0),
          contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          title: WayconetDialogHeader(
            title: 'Terbitkan Tagihan Baru',
            subtitle: 'Tagihan akan langsung muncul pada aplikasi pelanggan.',
            icon: LucideIcons.receiptText,
            onClose: busy ? null : () => Navigator.pop(ctx),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedCustomerId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pelanggan'),
                  items: customers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            '${c.nama} · ${c.paket} (${c.wilayah})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedCustomerId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: periodeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Periode (YYYY-MM)',
                    hintText: '2027-01',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: jatuhTempoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Jatuh Tempo (YYYY-MM-DD)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: jumlahCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText:
                        'Nominal (Opsional — kosongkan untuk tarif paket aktif)',
                    hintText: 'Contoh: 310000',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        final payload = <String, dynamic>{
                          'id_pelanggan': selectedCustomerId,
                          'periode': periodeCtrl.text.trim(),
                          'jatuh_tempo': jatuhTempoCtrl.text.trim(),
                        };
                        final parsed = double.tryParse(jumlahCtrl.text.trim());
                        if (parsed != null) payload['jumlah'] = parsed;
                        await ref.read(dioProvider).post('/bills', data: payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.success,
                              content: Text(
                                'Tagihan baru diterbitkan & langsung muncul di aplikasi Pelanggan!',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDlg(() => busy = false);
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
              child: Text(busy ? 'Menerbitkan...' : 'Terbitkan Tagihan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Pengajuan Paket & Tagihan Pelanggan',
            subtitle:
                'Setujui permintaan upgrade/perubahan paket pelanggan — otomatis update paket & buat tiket instalasi',
            trailing: Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _openCreateBillDialog,
                  icon: const Icon(LucideIcons.receiptText, size: 15),
                  label: const Text('Terbitkan Tagihan'),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(10),
                    minimumSize: const Size(38, 38),
                  ),
                  onPressed: _loadData,
                  child: const Icon(LucideIcons.refreshCw, size: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FigmaUnderlineTabs(
            activeKey: _statusTab,
            onChanged: (k) {
              setState(() => _statusTab = k);
              _loadData();
            },
            tabs: [
              UnderlineTabItem(
                key: 'menunggu',
                label: 'Menunggu',
                count: _counts['menunggu'],
              ),
              UnderlineTabItem(
                key: 'disetujui',
                label: 'Disetujui',
                count: _counts['disetujui'],
              ),
              UnderlineTabItem(
                key: 'ditolak',
                label: 'Ditolak',
                count: _counts['ditolak'],
              ),
              UnderlineTabItem(
                key: '',
                label: 'Semua',
                count: _counts['total'],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const WayconetSkeletonList(itemCount: 3, itemHeight: 118)
          else if (_requests.isEmpty)
            const WayconetCard(
              child: EmptyStateView(
                icon: LucideIcons.router,
                message: 'Tidak ada pengajuan paket pada filter ini.',
              ),
            )
          else
            ..._requests.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: WayconetCard(
                  padding: const EdgeInsets.all(18),
                  interactive: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          InitialsAvatar(name: r.namaPelanggan, radius: 18),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.namaPelanggan,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14.5,
                                    letterSpacing: -0.15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.wilayahPelanggan} · ${r.alamatPelanggan}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: r.tipe,
                            semanticKey: 'izin',
                            showDot: false,
                          ),
                          const SizedBox(width: 6),
                          StatusBadge(label: r.status),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.bgSubtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderDefault),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'PAKET LAMA',
                                    style: AppTextStyles.eyebrow,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    r.paketLama?.namaPaket ?? '-',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    formatRupiah(r.paketLama?.harga ?? 0),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                      fontFeatures:
                                          AppTextStyles.tabularFeatures,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppColors.actionPrimarySubtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Icon(
                                LucideIcons.arrowRight,
                                size: 15,
                                color: AppColors.actionPrimary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PAKET DIAJUKAN',
                                    style: AppTextStyles.eyebrow.copyWith(
                                      color: AppColors.actionPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    r.paketBaru?.namaPaket ?? '-',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: AppColors.actionPrimaryText,
                                    ),
                                  ),
                                  Text(
                                    formatRupiah(r.paketBaru?.harga ?? 0),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                      fontFeatures:
                                          AppTextStyles.tabularFeatures,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (r.catatan != null && r.catatan!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Catatan Pelanggan: "${r.catatan}"',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (r.nomorTiketInstalasi != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.ticket,
                              size: 14,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Tiket Instalasi Terkait: ${r.nomorTiketInstalasi}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                                fontFeatures: AppTextStyles.tabularFeatures,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (r.alasanPenolakan != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.ban,
                              size: 14,
                              color: AppColors.danger,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Alasan Penolakan: ${r.alasanPenolakan}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Divider(),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.clock,
                            size: 13,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Diajukan: ${formatDateTime(r.createdAt)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textTertiary,
                              fontFeatures: AppTextStyles.tabularFeatures,
                            ),
                          ),
                          const Spacer(),
                          if (r.status == 'menunggu') ...[
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.danger,
                                side: BorderSide(
                                  color: AppColors.danger.withValues(alpha: 0.45),
                                ),
                              ),
                              onPressed: () => _openRejectDialog(r),
                              icon: const Icon(LucideIcons.x, size: 14),
                              label: const Text('Tolak'),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success,
                              ),
                              onPressed: () => _openApproveDialog(r),
                              icon: const Icon(LucideIcons.check, size: 14),
                              label: const Text('Setujui & Proses'),
                            ),
                          ],
                        ],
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
