import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class PelangganDashboardTab extends ConsumerStatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const PelangganDashboardTab({
    super.key,
    required this.onNavigateTab,
  });

  @override
  ConsumerState<PelangganDashboardTab> createState() => _PelangganDashboardTabState();
}

class _PelangganDashboardTabState extends ConsumerState<PelangganDashboardTab> {
  bool _loading = true;
  String? _error;
  DateTime? _lastUpdated;
  Timer? _polling;

  List<BillModel> _bills = [];
  List<TicketModel> _tickets = [];
  List<PackageRequestModel> _packageRequests = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _polling = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _loadDashboard(silent: true);
    });
  }

  @override
  void dispose() {
    _polling?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboard({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final dio = ref.read(dioProvider);
      final results = await Future.wait([
        dio.get('/bills'),
        dio.get('/tickets'),
        dio.get('/package-requests'),
      ]);

      final bills = (results[0].data['data'] as List? ?? [])
          .map((e) => BillModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final tickets = (results[1].data['data'] as List? ?? [])
          .map((e) => TicketModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final pkgReqs = (results[2].data['data'] as List? ?? [])
          .map((e) => PackageRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();

      if (mounted) {
        setState(() {
          _bills = bills;
          _tickets = tickets;
          _packageRequests = pkgReqs;
          _lastUpdated = DateTime.now();
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _error = extractApiError(e);
        });
      }
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  String _shortPeriod(String periode) {
    final parts = periode.split('-');
    if (parts.length == 2) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
      ];
      final m = int.tryParse(parts[1]) ?? 1;
      if (m >= 1 && m <= 12) {
        return '${months[m - 1]} ${parts[0].substring(2)}';
      }
    }
    return periode;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(pelangganDataVersionProvider, (prev, next) {
      if (prev != null && prev != next && mounted) {
        _loadDashboard(silent: true);
      }
    });

    final user = ref.watch(authProvider).user;
    final pelanggan = user?.pelanggan;
    final paket = pelanggan?.paket;

    final unpaidBills = _bills.where((b) => b.status == 'belum_bayar').toList();
    final paidBills = _bills.where((b) => b.status == 'lunas').toList();
    final totalUnpaid = unpaidBills.fold<double>(0, (s, b) => s + b.jumlah);
    final nearestUnpaid = unpaidBills.isNotEmpty ? unpaidBills.last : null;
    final paidRatio = _bills.isNotEmpty ? (paidBills.length / _bills.length) : 1.0;

    final activeTickets = _tickets.where((t) => t.status != 'selesai').toList();
    final completedTickets = _tickets.where((t) => t.status == 'selesai').toList();
    final featuredTicket = activeTickets.isNotEmpty
        ? activeTickets.first
        : (_tickets.isNotEmpty ? _tickets.first : null);
    final hasActiveOutage = activeTickets.any((t) => t.jenis == 'gangguan');

    PackageRequestModel? pendingPackage;
    for (final r in _packageRequests) {
      if (r.status == 'menunggu') {
        pendingPackage = r;
        break;
      }
    }

    // Determine live connection health status
    final String healthTitle;
    final Color healthDot;
    if (hasActiveOutage) {
      healthTitle = 'Gangguan Sedang Ditangani';
      healthDot = const Color(0xFFFBBF24);
    } else if (pelanggan?.statusLangganan == 'tunggakan' || unpaidBills.isNotEmpty) {
      healthTitle = 'Aktif · Ada Tagihan Belum Lunas';
      healthDot = const Color(0xFFFBBF24);
    } else if (pelanggan?.statusLangganan == 'berhenti') {
      healthTitle = 'Layanan Nonaktif';
      healthDot = const Color(0xFFF87171);
    } else {
      healthTitle = 'Koneksi Fiber Normal & Stabil';
      healthDot = const Color(0xFF4ADE80);
    }

    final recentBills = _bills.take(6).toList().reversed.toList();
    final maxBillAmount = recentBills.fold<double>(
      1,
      (m, b) => b.jumlah > m ? b.jumlah : m,
    );

    final updatedText = _lastUpdated != null
        ? 'Live · ${DateFormat('HH:mm').format(_lastUpdated!)} WIB'
        : 'Memuat...';

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.read(authProvider.notifier).refreshMe(),
          _loadDashboard(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. DARK PETROL-TEAL CONNECTION & SUBSCRIPTION HERO
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.brandHero,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
              ),
              boxShadow: AppShadows.floating,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(color: healthDot, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                updatedText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (pelanggan != null) StatusBadge(label: pelanggan.statusLangganan),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${_greeting()}, ${user?.firstName ?? "Pelanggan"}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${pelanggan?.wilayah?.namaWilayah ?? "Wayconet"} · ${pelanggan?.alamat ?? "-"}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 15),

                // Telemetry Panel inside Hero
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${paket?.kecepatanMbps ?? 0}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                height: 1.0,
                              ),
                            ),
                            Text(
                              'Mbps',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              paket?.namaPaket ?? 'Paket Wayconet Fiber',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatRupiah(paket?.harga ?? 0)} / bulan · Unlimited Fiber',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(color: healthDot, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    healthTitle,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Quick Action Row inside Hero
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brandHero,
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => widget.onNavigateTab(3),
                        icon: const Icon(LucideIcons.creditCard, size: 15),
                        label: Text(
                          unpaidBills.isNotEmpty ? 'Bayar (${unpaidBills.length})' : 'Tagihan',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => widget.onNavigateTab(1),
                        icon: const Icon(LucideIcons.headset, size: 15),
                        label: const Text(
                          'Lapor',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => widget.onNavigateTab(2),
                        icon: const Icon(LucideIcons.zap, size: 15),
                        label: const Text(
                          'Upgrade',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            WayconetCard(
              color: AppColors.dangerBg,
              borderColor: AppColors.danger.withValues(alpha: 0.3),
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(LucideIcons.circleAlert, color: AppColors.danger, size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger)),
                  ),
                  TextButton(onPressed: _loadDashboard, child: const Text('Coba Lagi')),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          if (_loading)
            const WayconetSkeletonGrid(count: 2)
          else ...[
            // 2. URGENT BILLING OR PACKAGE REQUEST BANNERS
            if (unpaidBills.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.warningDot.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.warningDot.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.receiptText, color: AppColors.warning, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${unpaidBills.length} Tagihan Belum Dibayar · ${formatRupiah(totalUnpaid)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.warning,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nearestUnpaid != null
                                ? 'Periode ${nearestUnpaid.periode} · Jatuh tempo ${formatDateId(nearestUnpaid.jatuhTempo)}'
                                : 'Segera selesaikan pembayaran agar layanan tetap lancar.',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.warning,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      ),
                      onPressed: () => widget.onNavigateTab(3),
                      child: const Text('Bayar', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (pendingPackage != null) ...[
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => widget.onNavigateTab(2),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.tealStatusBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.tealStatus.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.trendingUp, color: AppColors.tealStatus, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pengajuan ${pendingPackage.paketBaru?.namaPaket ?? "Paket Baru"} Sedang Diproses',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.tealStatus,
                              ),
                            ),
                            const Text(
                              'Menunggu persetujuan Admin Operasional & jadwal teknisi.',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.tealStatus),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 3. 2x2 MONITORING KPI CARDS
            Row(
              children: [
                Expanded(
                  child: _CustomerKpiCard(
                    title: 'Tagihan Aktif',
                    value: unpaidBills.isEmpty ? 'Lunas' : formatRupiahCompact(totalUnpaid),
                    subtitle: unpaidBills.isEmpty
                        ? 'Tidak ada tunggakan'
                        : '${unpaidBills.length} tagihan belum bayar',
                    subtitleColor: unpaidBills.isEmpty ? AppColors.success : AppColors.danger,
                    icon: LucideIcons.wallet,
                    accent: unpaidBills.isEmpty ? AppColors.success : AppColors.danger,
                    onTap: () => widget.onNavigateTab(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CustomerKpiCard(
                    title: 'Tiket Gangguan',
                    value: '${activeTickets.length}',
                    valueSuffix: 'aktif',
                    subtitle: '${completedTickets.length} laporan selesai ditangani',
                    icon: LucideIcons.headset,
                    accent: activeTickets.isNotEmpty ? AppColors.warning : AppColors.actionPrimary,
                    onTap: () => widget.onNavigateTab(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _CustomerKpiCard(
                    title: 'Riwayat Lunas',
                    value: '${paidBills.length}',
                    valueSuffix: '/ ${_bills.length} bln',
                    subtitle: '${(paidRatio * 100).round()}% tagihan terbayar',
                    icon: LucideIcons.shieldCheck,
                    accent: AppColors.success,
                    progress: paidRatio,
                    onTap: () => widget.onNavigateTab(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CustomerKpiCard(
                    title: 'Bandwidth Aktif',
                    value: '${paket?.kecepatanMbps ?? 0}',
                    valueSuffix: 'Mbps',
                    subtitle: paket?.namaPaket ?? 'Paket Wayconet',
                    icon: LucideIcons.gauge,
                    accent: AppColors.tealStatus,
                    onTap: () => widget.onNavigateTab(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 4. LIVE TICKET PROGRESS TRACKER CARD
            WayconetCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pantauan Progres Tiket Terakhir',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pembaruan status penanganan teknisi secara real-time',
                              style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigateTab(1),
                        child: const Text('Semua Tiket →'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (featuredTicket == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.bgSubtle,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.wifi, color: AppColors.success, size: 19),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Belum ada laporan gangguan. Koneksi internet Anda berjalan normal.',
                              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ),
                          TextButton(
                            onPressed: () => widget.onNavigateTab(1),
                            child: const Text('Lapor'),
                          ),
                        ],
                      ),
                    )
                  else
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => widget.onNavigateTab(1),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.bgSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderDefault),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  featuredTicket.nomorTiket,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                                const Spacer(),
                                StatusBadge(label: featuredTicket.prioritas, fontSize: 10.5),
                                const SizedBox(width: 6),
                                StatusBadge(label: featuredTicket.status, fontSize: 10.5),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              featuredTicket.judul,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              featuredTicket.namaTeknisi != null
                                  ? 'Teknisi: ${featuredTicket.namaTeknisi}'
                                  : 'Menunggu penugasan teknisi on-duty dari Admin',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 14),
                            _TicketProgressStepper(status: featuredTicket.status),
                            if (featuredTicket.catatanPenyelesaian != null &&
                                featuredTicket.catatanPenyelesaian!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: AppColors.successBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Catatan Teknisi: ${featuredTicket.catatanPenyelesaian}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 5. MONITORING TAGIHAN 6 BULAN TERAKHIR (Visual Bar Timeline)
            WayconetCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ringkasan Tagihan 6 Bulan Terakhir',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pantau status pembayaran bulanan paket internet Anda',
                              style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigateTab(3),
                        child: const Text('Kelola →'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (recentBills.isEmpty)
                    const EmptyStateView(
                      icon: LucideIcons.receiptText,
                      message: 'Belum ada riwayat tagihan tercatat.',
                    )
                  else ...[
                    SizedBox(
                      height: 138,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: recentBills.map((bill) {
                          final isPaid = bill.status == 'lunas';
                          final ratio = (bill.jumlah / maxBillAmount).clamp(0.25, 1.0);
                          final barColor = isPaid ? AppColors.actionPrimary : AppColors.dangerDot;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => widget.onNavigateTab(3),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      formatRupiahCompact(bill.jumlah).replaceAll('Rp ', ''),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isPaid ? AppColors.textSecondary : AppColors.danger,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 5),
                                    Container(
                                      height: 76 * ratio,
                                      width: double.infinity,
                                      constraints: const BoxConstraints(maxWidth: 34),
                                      decoration: BoxDecoration(
                                        color: barColor.withValues(alpha: isPaid ? 0.85 : 0.9),
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                                      ),
                                      alignment: Alignment.topCenter,
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Icon(
                                        isPaid ? LucideIcons.check : LucideIcons.circleAlert,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _shortPeriod(bill.periode),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        _MiniLegendDot(color: AppColors.actionPrimary, label: 'Lunas'),
                        SizedBox(width: 14),
                        _MiniLegendDot(color: AppColors.dangerDot, label: 'Belum bayar'),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _CustomerKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String? valueSuffix;
  final String subtitle;
  final Color? subtitleColor;
  final IconData icon;
  final Color accent;
  final double? progress;
  final VoidCallback onTap;

  const _CustomerKpiCard({
    required this.title,
    required this.value,
    this.valueSuffix,
    required this.subtitle,
    this.subtitleColor,
    required this.icon,
    required this.accent,
    this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WayconetCard(
      padding: const EdgeInsets.all(14),
      interactive: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: AppTextStyles.kpiValue.copyWith(fontSize: 21),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
                if (valueSuffix != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    valueSuffix!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: subtitleColor ?? AppColors.textTertiary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: progress!.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: AppColors.bgMuted,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ],
        ),
      );
  }
}

class _TicketProgressStepper extends StatelessWidget {
  final String status;

  const _TicketProgressStepper({required this.status});

  int get _activeStep {
    switch (status) {
      case 'baru':
        return 0;
      case 'ditugaskan':
        return 1;
      case 'dikerjakan':
        return 2;
      case 'selesai':
        return 3;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Dibuat', 'Ditugaskan', 'Dikerjakan', 'Selesai'];
    final active = _activeStep;

    return Row(
      children: List.generate(labels.length, (idx) {
        final done = idx <= active;
        final isLast = idx == labels.length - 1;
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 2.5,
                      color: idx == 0
                          ? Colors.transparent
                          : (idx <= active ? AppColors.actionPrimary : AppColors.borderDefault),
                    ),
                  ),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: done ? AppColors.actionPrimary : AppColors.bgSurface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: done ? AppColors.actionPrimary : AppColors.borderStrong,
                        width: 1.8,
                      ),
                    ),
                    child: done
                        ? const Icon(LucideIcons.check, size: 11, color: Colors.white)
                        : Center(
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: AppColors.borderStrong,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                  ),
                  Expanded(
                    child: Container(
                      height: 2.5,
                      color: isLast
                          ? Colors.transparent
                          : (idx < active ? AppColors.actionPrimary : AppColors.borderDefault),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                labels[idx],
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: idx == active ? FontWeight.w700 : FontWeight.w500,
                  color: done ? AppColors.actionPrimary : AppColors.textTertiary,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _MiniLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _MiniLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
