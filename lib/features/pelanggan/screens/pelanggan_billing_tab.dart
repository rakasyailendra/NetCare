import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class PelangganBillingTab extends ConsumerStatefulWidget {
  const PelangganBillingTab({super.key});

  @override
  ConsumerState<PelangganBillingTab> createState() => _PelangganBillingTabState();
}

class _PelangganBillingTabState extends ConsumerState<PelangganBillingTab> {
  String _statusFilter = '';
  bool _loading = true;
  List<BillModel> _allBills = [];
  Timer? _polling;

  @override
  void initState() {
    super.initState();
    _loadBills();
    _polling = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted) _loadBills(silent: true);
    });
  }

  @override
  void dispose() {
    _polling?.cancel();
    super.dispose();
  }

  Future<void> _loadBills({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await ref.read(dioProvider).get('/bills');
      final list = (res.data['data'] as List? ?? [])
          .map((e) => BillModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted) {
        setState(() {
          _allBills = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
          );
        }
      }
    }
  }

  String _formatPeriodeId(String periode) {
    final parts = periode.split('-');
    if (parts.length == 2) {
      const months = [
        'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
        'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
      ];
      final m = int.tryParse(parts[1]) ?? 0;
      if (m >= 1 && m <= 12) {
        return '${months[m - 1]} ${parts[0]}';
      }
    }
    return periode;
  }

  ({String text, Color color, Color bg})? _dueInfo(BillModel bill) {
    if (bill.status == 'lunas') return null;
    final due = DateTime.tryParse(bill.jatuhTempo);
    if (due == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    final diff = dueDay.difference(today).inDays;

    if (diff < 0) {
      return (
        text: 'Lewat jatuh tempo ${-diff} hari',
        color: AppColors.danger,
        bg: AppColors.dangerBg,
      );
    }
    if (diff == 0) {
      return (
        text: 'Jatuh tempo hari ini',
        color: AppColors.warning,
        bg: AppColors.warningBg,
      );
    }
    if (diff <= 5) {
      return (
        text: 'Jatuh tempo $diff hari lagi',
        color: AppColors.warning,
        bg: AppColors.warningBg,
      );
    }
    return (
      text: 'Jatuh tempo ${formatDateId(bill.jatuhTempo)}',
      color: AppColors.textSecondary,
      bg: AppColors.bgMuted,
    );
  }

  String _vaNumberFor(BillModel bill, String bank) {
    final prefix = switch (bank) {
      'BCA' => '3901',
      'Mandiri' => '8890',
      'BRI' => '2621',
      _ => '8277',
    };
    final cust = bill.idPelanggan.toString().padLeft(4, '0');
    final inv = bill.id.toString().padLeft(4, '0');
    return '$prefix $cust $inv';
  }

  String _retailCodeFor(BillModel bill) {
    final cleanPeriod = bill.periode.replaceAll('-', '');
    return 'WCN-$cleanPeriod-${bill.id.toString().padLeft(4, '0')}';
  }

  String _receiptRefFor(BillModel bill) {
    return 'TRX-WCN-${bill.periode.replaceAll('-', '')}-${bill.id.toString().padLeft(4, '0')}';
  }

  Future<void> _copyText(String label, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('$label ($text) disalin.'),
        ),
      );
    }
  }

  Future<void> _openPayDialog(BillModel bill) async {
    String selectedMethod = 'QRIS';
    String selectedBank = 'BCA';
    bool paying = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Widget methodTile(String val, String title, String sub, IconData icon) {
            final sel = selectedMethod == val;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: paying ? null : () => setDialogState(() => selectedMethod = val),
              child: Container(
                padding: const EdgeInsets.all(11),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: sel ? AppColors.bgSelected : AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: sel ? AppColors.actionPrimary : AppColors.borderDefault,
                    width: sel ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: sel ? AppColors.actionPrimarySubtle : AppColors.bgMuted,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        icon,
                        size: 19,
                        color: sel ? AppColors.actionPrimary : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          Text(sub, style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary)),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: AppMotion.fast,
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sel ? AppColors.actionPrimary : Colors.transparent,
                        border: Border.all(
                          color: sel ? AppColors.actionPrimary : AppColors.borderStrong,
                          width: 1.5,
                        ),
                      ),
                      child: sel
                          ? const Icon(LucideIcons.check, size: 11, color: Colors.white)
                          : null,
                    ),
                  ],
                ),
              ),
            );
          }

          final vaNumber = _vaNumberFor(bill, selectedBank);
          final retailCode = _retailCodeFor(bill);

          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WayconetDialogHeader(
                      title: 'Pembayaran Tagihan',
                      icon: LucideIcons.creditCard,
                      onClose: paying ? null : () => Navigator.pop(ctx),
                    ),
                    const SizedBox(height: 8),

                    // Invoice Summary Box
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.brandHero,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Periode ${_formatPeriodeId(bill.periode)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                bill.namaPaket,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatRupiah(bill.jumlah),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Jatuh tempo: ${formatDateId(bill.jatuhTempo)} · Bebas biaya admin',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    const Text(
                      'Pilih Metode Pembayaran',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    methodTile('QRIS', 'QRIS Instant', 'Verifikasi otomatis real-time (GoPay/OVO/DANA/M-Banking)',
                        LucideIcons.zap),
                    methodTile('Virtual Account', 'Virtual Account Bank', 'Transfer VA BCA / Mandiri / BRI / BNI',
                        LucideIcons.building2),
                    methodTile('Minimarket', 'Gerai Minimarket', 'Bayar di kasir Alfamart / Indomaret',
                        LucideIcons.creditCard),

                    const SizedBox(height: 6),

                    // Tailored Live Payment Instruction Panel
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgSubtle,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderDefault),
                      ),
                      child: switch (selectedMethod) {
                        'QRIS' => Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.borderDefault),
                                ),
                                child: const Icon(LucideIcons.zap, size: 26, color: AppColors.brandHero),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'WAYCONET · CV Warajaya Solve Techindo',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Pindai QRIS atau tekan Konfirmasi Bayar untuk menyelesaikan pembayaran instan.',
                                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.35),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        'Virtual Account' => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: ['BCA', 'Mandiri', 'BRI', 'BNI']
                                    .map(
                                      (bank) => ChoiceChip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(bank, style: const TextStyle(fontSize: 11.5)),
                                        selected: selectedBank == bank,
                                        onSelected: paying
                                            ? null
                                            : (_) => setDialogState(() => selectedBank = bank),
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Nomor Virtual Account $selectedBank',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                        ),
                                        Text(
                                          vaNumber,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            fontFamily: 'monospace',
                                            color: AppColors.actionPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    ),
                                    onPressed: () => _copyText('Nomor VA $selectedBank', vaNumber.replaceAll(' ', '')),
                                    icon: const Icon(LucideIcons.copy, size: 13),
                                    label: const Text('Salin', style: TextStyle(fontSize: 12)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        _ => Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Kode Pembayaran Alfamart / Indomaret',
                                      style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                    ),
                                    Text(
                                      retailCode,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        fontFamily: 'monospace',
                                        color: AppColors.actionPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                ),
                                onPressed: () => _copyText('Kode Pembayaran', retailCode),
                                icon: const Icon(LucideIcons.copy, size: 13),
                                label: const Text('Salin', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                      },
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: paying ? null : () => Navigator.pop(ctx),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: paying
                              ? null
                              : () async {
                                  setDialogState(() => paying = true);
                                  final methodPayload = selectedMethod == 'Virtual Account'
                                      ? 'Virtual Account ($selectedBank)'
                                      : selectedMethod;
                                  try {
                                    final res = await ref.read(dioProvider).post('/payments', data: {
                                      'id_tagihan': bill.id,
                                      'metode_bayar': methodPayload,
                                      'jumlah_bayar': bill.jumlah,
                                    });
                                    final tx = res.data['data']?['transaksi'] as Map<String, dynamic>?;
                                    if (ctx.mounted) Navigator.pop(ctx);

                                    // Refresh local bills, user subscription status, and Beranda KPIs
                                    // without ever remounting the shell or switching tabs.
                                    ref.read(pelangganDataVersionProvider.notifier).state++;
                                    await Future.wait([
                                      _loadBills(silent: true),
                                      ref.read(authProvider.notifier).refreshMe(),
                                    ]);

                                    if (mounted) {
                                      await _showReceiptDialog(
                                        bill,
                                        methodPayload,
                                        tx?['waktu_bayar']?.toString(),
                                      );
                                    }
                                  } catch (e) {
                                    setDialogState(() => paying = false);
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
                          icon: paying
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(LucideIcons.shieldCheck, size: 15),
                          label: Text(paying ? 'Memproses...' : 'Konfirmasi Bayar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showReceiptDialog(BillModel bill, String method, String? paidAt) async {
    final refCode = _receiptRefFor(bill);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: const BoxDecoration(
                      color: AppColors.successBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.circleCheck, color: AppColors.success, size: 28),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Bukti Pembayaran Digital',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Center(child: StatusBadge(label: 'Lunas', semanticKey: 'lunas')),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.bgSubtle,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppColors.borderDefault),
                  ),
                  child: Column(
                    children: [
                      _ReceiptLine(label: 'No. Referensi', value: refCode, mono: true),
                      _ReceiptLine(label: 'Periode', value: _formatPeriodeId(bill.periode)),
                      _ReceiptLine(label: 'Paket', value: bill.namaPaket),
                      _ReceiptLine(label: 'Metode Bayar', value: method),
                      _ReceiptLine(label: 'Waktu Bayar', value: formatDateTime(paidAt)),
                      const Divider(height: 16),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Total Dibayar',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            formatRupiah(bill.jumlah),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.actionPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _copyText('No. Referensi', refCode),
                        icon: const Icon(LucideIcons.copy, size: 14),
                        label: const Text('Salin Ref'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Selesai'),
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

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(pelangganDataVersionProvider, (prev, next) {
      if (prev != null && prev != next && mounted) {
        _loadBills(silent: true);
      }
    });

    final unpaidBills = _allBills.where((b) => b.status == 'belum_bayar').toList();
    final paidBills = _allBills.where((b) => b.status == 'lunas').toList();
    final totalUnpaid = unpaidBills.fold<double>(0, (s, b) => s + b.jumlah);
    final totalPaid = paidBills.fold<double>(0, (s, b) => s + b.jumlah);
    final nearestUnpaid = unpaidBills.isNotEmpty ? unpaidBills.last : null;

    final filtered = _statusFilter.isEmpty
        ? _allBills
        : _allBills.where((b) => b.status == _statusFilter).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          _loadBills(),
          ref.read(authProvider.notifier).refreshMe(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. TOP BILLING SUMMARY CARD
          WayconetCard(
            padding: const EdgeInsets.all(18),
            color: unpaidBills.isNotEmpty ? AppColors.bgSurface : AppColors.bgSelected,
            borderColor: unpaidBills.isNotEmpty
                ? AppColors.warningDot.withValues(alpha: 0.4)
                : AppColors.actionPrimary.withValues(alpha: 0.3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: unpaidBills.isNotEmpty ? AppColors.warningBg : AppColors.successBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        unpaidBills.isNotEmpty
                            ? LucideIcons.receiptText
                            : LucideIcons.shieldCheck,
                        color: unpaidBills.isNotEmpty ? AppColors.warning : AppColors.success,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            unpaidBills.isNotEmpty
                                ? 'Total Tagihan Belum Bayar'
                                : 'Status Pembayaran Anda',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            unpaidBills.isNotEmpty ? formatRupiah(totalUnpaid) : 'Semua Tagihan Lunas',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: unpaidBills.isNotEmpty ? AppColors.textPrimary : AppColors.success,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: unpaidBills.isNotEmpty ? '${unpaidBills.length} aktif' : 'Lunas',
                      semanticKey: unpaidBills.isNotEmpty ? 'belum_bayar' : 'lunas',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _BillingMiniCell(
                        label: 'Sudah Dibayar',
                        value: formatRupiahCompact(totalPaid),
                        sub: '${paidBills.length} periode lunas',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _BillingMiniCell(
                        label: 'Jatuh Tempo Terdekat',
                        value: nearestUnpaid != null
                            ? formatDateId(nearestUnpaid.jatuhTempo)
                            : 'Tidak ada',
                        sub: nearestUnpaid != null
                            ? _formatPeriodeId(nearestUnpaid.periode)
                            : 'Layanan aktif lancar',
                      ),
                    ),
                  ],
                ),
                if (nearestUnpaid != null) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _openPayDialog(nearestUnpaid),
                      icon: const Icon(LucideIcons.zap, size: 16),
                      label: Text(
                        'Bayar Tagihan Terdekat (${_formatPeriodeId(nearestUnpaid.periode)})',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. FILTER TABS WITH LIVE COUNTS
          FigmaUnderlineTabs(
            activeKey: _statusFilter,
            onChanged: (k) => setState(() => _statusFilter = k),
            tabs: [
              UnderlineTabItem(key: '', label: 'Semua', count: _allBills.length),
              UnderlineTabItem(key: 'belum_bayar', label: 'Belum bayar', count: unpaidBills.length),
              UnderlineTabItem(key: 'lunas', label: 'Lunas', count: paidBills.length),
            ],
          ),
          const SizedBox(height: 14),

          // 3. BILL LIST
          if (_loading)
            const WayconetSkeletonList(itemCount: 3, itemHeight: 112)
          else if (filtered.isEmpty)
            WayconetCard(
              child: EmptyStateView(
                icon: LucideIcons.receiptText,
                message: _statusFilter == 'belum_bayar'
                    ? 'Tidak ada tagihan yang belum dibayar.'
                    : 'Tidak ada data tagihan pada kategori ini.',
              ),
            )
          else
            ...filtered.map((bill) {
              final due = _dueInfo(bill);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: WayconetCard(
                  padding: const EdgeInsets.all(16),
                  borderColor: bill.status == 'belum_bayar'
                      ? AppColors.actionPrimary.withValues(alpha: 0.35)
                      : AppColors.borderDefault,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tagihan ${_formatPeriodeId(bill.periode)}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                                Text(
                                  'Periode ${bill.periode} · ${bill.namaPaket}',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(label: bill.status),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              formatRupiah(bill.jumlah),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.actionPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (due != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: due.bg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                due.text,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: due.color,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (bill.status == 'lunas') ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.successBg,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.circleCheck, size: 15, color: AppColors.success),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Lunas${bill.metodeBayarTerakhir != null ? " via ${bill.metodeBayarTerakhir}" : ""}${bill.waktuBayarTerakhir != null ? " · ${formatDateTime(bill.waktuBayarTerakhir)}" : ""}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                ),
                                onPressed: () => _showReceiptDialog(
                                  bill,
                                  bill.metodeBayarTerakhir ?? 'QRIS',
                                  bill.waktuBayarTerakhir,
                                ),
                                child: const Text('Bukti →', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (bill.status == 'belum_bayar') ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton.icon(
                            onPressed: () => _openPayDialog(bill),
                            icon: const Icon(LucideIcons.creditCard, size: 15),
                            label: const Text('Bayar Sekarang'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _BillingMiniCell extends StatelessWidget {
  final String label;
  final String value;
  final String sub;

  const _BillingMiniCell({
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bgSubtle,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            sub,
            style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ReceiptLine extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;

  const _ReceiptLine({
    required this.label,
    required this.value,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFamily: mono ? 'monospace' : null,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
