import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/utils/file_downloader.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/admin_providers.dart';

/// Matches Figma Image 13: Laporan Keuangan (Khusus Superadmin + 3 KPIs + Metode Pembayaran + Pendapatan per Paket + Detail).
class SuperadminFinanceReportPage extends ConsumerStatefulWidget {
  const SuperadminFinanceReportPage({super.key});

  @override
  ConsumerState<SuperadminFinanceReportPage> createState() =>
      _SuperadminFinanceReportPageState();
}

class _SuperadminFinanceReportPageState
    extends ConsumerState<SuperadminFinanceReportPage> {
  String _selectedPeriode = ''; // '' = semua periode (4 bulan)
  String _statusFilter = '';
  int? _paketId;

  bool _loading = true;
  bool _exporting = false;
  bool _showBillDetails = false;

  double _tagihanDiterbitkan = 0;
  double _pembayaranDiterima = 0;
  double _persenTerbayar = 0;
  int _pelangganAktif = 0;
  double _rataHariBayar = 0;
  double _deltaHariBayar = -0.8;
  int _totalTransaksi = 0;
  String _fastestInsight = '';

  List<PaketModel> _packages = [];
  List<PaymentMethodStat> _methods = [];
  List<PackageRevenueStat> _packageStats = [];
  List<BillModel> _details = [];

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  Future<void> _initLoad() async {
    try {
      final pkgRes = await ref.read(dioProvider).get('/packages');
      _packages = (pkgRes.data['data'] as List? ?? [])
          .map((e) => PaketModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {}
    await _loadFinance();
  }

  Future<void> _loadFinance() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{};
      if (_selectedPeriode.isNotEmpty) params['periode'] = _selectedPeriode;
      if (_statusFilter.isNotEmpty) params['status'] = _statusFilter;
      if (_paketId != null) params['paket_id'] = _paketId;

      final res = await ref.read(dioProvider).get('/reports/finance', queryParameters: params);
      final data = res.data['data'] as Map<String, dynamic>;
      final ring = data['ringkasan'] as Map<String, dynamic>? ?? {};

      setState(() {
        _tagihanDiterbitkan = (ring['tagihan_diterbitkan'] as num?)?.toDouble() ?? 0;
        _pembayaranDiterima = (ring['pembayaran_diterima'] as num?)?.toDouble() ?? 0;
        _persenTerbayar = (ring['persen_terbayar'] as num?)?.toDouble() ?? 0;
        _pelangganAktif = (ring['pelanggan_aktif'] as num?)?.toInt() ?? 0;
        _rataHariBayar = (ring['rata_rata_hari_bayar'] as num?)?.toDouble() ?? 0;
        _deltaHariBayar = (ring['delta_hari_bayar'] as num?)?.toDouble() ?? -0.8;
        _totalTransaksi = (ring['total_transaksi'] as num?)?.toInt() ?? 0;
        _fastestInsight = (data['metode_tercepat_insight'] ?? '').toString();

        _methods = (data['metode_pembayaran'] as List? ?? [])
            .map((e) => PaymentMethodStat.fromJson(e as Map<String, dynamic>))
            .toList();
        _packageStats = (data['pendapatan_per_paket'] as List? ?? [])
            .map((e) => PackageRevenueStat.fromJson(e as Map<String, dynamic>))
            .toList();
        _details = (data['detail'] as List? ?? [])
            .map((e) => BillModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    }
  }

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final params = <String, dynamic>{'format': format};
      if (_selectedPeriode.isNotEmpty) params['periode'] = _selectedPeriode;
      if (_statusFilter.isNotEmpty) params['status'] = _statusFilter;
      if (_paketId != null) params['paket_id'] = _paketId;

      final res = await ref.read(dioProvider).get<List<int>>(
        '/reports/finance/export',
        queryParameters: params,
        options: Options(responseType: ResponseType.bytes),
      );
      final isPdf = format == 'pdf';
      final msg = await downloadExportFile(
        bytes: Uint8List.fromList(res.data ?? <int>[]),
        filename: 'laporan-keuangan-${_selectedPeriode.isEmpty ? "rekap" : _selectedPeriode}.${isPdf ? "pdf" : "csv"}',
        mimeType: isPdf ? 'application/pdf' : 'text/csv; charset=utf-8',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.success, content: Text(msg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _periodLabel(String ym) {
    if (ym.isEmpty) return '4 Bulan Terakhir';
    final dt = DateTime.tryParse('$ym-01');
    if (dt == null) return ym;
    try {
      return DateFormat('MMMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return ym;
    }
  }

  IconData _methodIcon(String method) {
    final m = method.toLowerCase();
    if (m.contains('qris')) return LucideIcons.zap;
    if (m.contains('virtual') || m.contains('bank')) return LucideIcons.building2;
    return LucideIcons.creditCard;
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(adminSearchQueryProvider).trim().toLowerCase();
    final now = DateTime.now();
    final periods = [
      '',
      ...List.generate(6, (i) => DateFormat('yyyy-MM').format(DateTime(now.year, now.month - i, 1))),
    ];

    final filteredPackages = _packageStats.where((p) {
      if (search.isEmpty) return true;
      return p.namaPaket.toLowerCase().contains(search);
    }).toList();

    final filteredDetails = _details.where((b) {
      if (search.isEmpty) return true;
      return b.namaPelanggan.toLowerCase().contains(search) ||
          b.namaPaket.toLowerCase().contains(search) ||
          b.namaWilayah.toLowerCase().contains(search);
    }).toList();

    final totalPelPkg = filteredPackages.fold<int>(0, (s, p) => s + p.jumlahPelanggan);
    final totalTagPkg = filteredPackages.fold<double>(0, (s, p) => s + p.totalTagihan);
    final totalBayPkg = filteredPackages.fold<double>(0, (s, p) => s + p.totalTerbayar);
    final totalLunasPct = totalTagPkg > 0 ? (totalBayPkg / totalTagPkg) * 100 : 0.0;

    return RefreshIndicator(
      onRefresh: _loadFinance,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Laporan Keuangan',
            subtitle: 'Tagihan dan pembayaran pelanggan. Halaman ini tidak tampil untuk Admin Operasional.',
            badge: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.tealStatusBg,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: AppColors.tealStatus.withValues(alpha: 0.2)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.lock, size: 11, color: AppColors.tealStatus),
                  SizedBox(width: 5),
                  Text(
                    'Khusus Superadmin',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.tealStatus),
                  ),
                ],
              ),
            ),
            trailing: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _export('pdf'),
                  icon: const Icon(LucideIcons.fileText, size: 15),
                  label: const Text('Export PDF'),
                ),
                ElevatedButton.icon(
                  onPressed: _exporting ? null : () => _export('excel'),
                  icon: const Icon(LucideIcons.download, size: 15),
                  label: const Text('Export Excel'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Filter Toolbar (matching Figma Image 13)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 205,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedPeriode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.calendar, size: 15),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: periods
                      .map((p) => DropdownMenuItem(value: p, child: Text(_periodLabel(p), style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _selectedPeriode = v ?? '');
                    _loadFinance();
                  },
                ),
              ),
              SizedBox(
                width: 195,
                child: DropdownButtonFormField<String>(
                  initialValue: _statusFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.receiptText, size: 15),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Semua status tagihan', style: TextStyle(fontSize: 13))),
                    DropdownMenuItem(value: 'lunas', child: Text('Lunas', style: TextStyle(fontSize: 13))),
                    DropdownMenuItem(value: 'belum_bayar', child: Text('Belum bayar', style: TextStyle(fontSize: 13))),
                  ],
                  onChanged: (v) {
                    setState(() => _statusFilter = v ?? '');
                    _loadFinance();
                  },
                ),
              ),
              SizedBox(
                width: 185,
                child: DropdownButtonFormField<int?>(
                  initialValue: _paketId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.wifi, size: 15),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Semua paket', style: TextStyle(fontSize: 13))),
                    ..._packages.map(
                      (p) => DropdownMenuItem(value: p.id, child: Text(p.namaPaket, style: const TextStyle(fontSize: 13))),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _paketId = v);
                    _loadFinance();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (_loading) ...[
            const WayconetSkeletonGrid(count: 3),
            const SizedBox(height: 18),
            const WayconetSkeletonList(itemCount: 3, itemHeight: 96),
          ] else ...[
            // 3 Top KPI Cards
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 760 ? 3 : 1;
                final w = (constraints.maxWidth - (cols - 1) * 14) / cols;
                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Tagihan diterbitkan (${_periodLabel(_selectedPeriode)})',
                        value: formatRupiahCompact(_tagihanDiterbitkan),
                        subtitle: '$_pelangganAktif pelanggan aktif',
                        icon: LucideIcons.receiptText,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Pembayaran diterima',
                        value: formatRupiahCompact(_pembayaranDiterima),
                        subtitle: '${_persenTerbayar.toStringAsFixed(1).replaceAll('.', ',')}% dari tagihan',
                        icon: LucideIcons.wallet,
                        accentColor: AppColors.success,
                        accentBg: AppColors.successBg,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Rata-rata hari bayar',
                        value: _rataHariBayar.toStringAsFixed(1).replaceAll('.', ','),
                        valueSuffix: 'hari',
                        subtitle: '↘ ${_deltaHariBayar.abs().toStringAsFixed(1).replaceAll('.', ',')} hari lebih cepat',
                        subtitleColor: AppColors.success,
                        icon: LucideIcons.calendarCheck,
                        accentColor: AppColors.info,
                        accentBg: AppColors.infoBg,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // Metode Pembayaran Card (matches Figma Image 13)
            WayconetCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Metode pembayaran (${_periodLabel(_selectedPeriode)})',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Persentase dari $_totalTransaksi transaksi',
                    style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                  ),
                  const SizedBox(height: 18),
                  if (_methods.isEmpty)
                    const EmptyStateView(message: 'Belum ada transaksi lunas pada filter ini.')
                  else
                    ..._methods.map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppColors.bgSubtle,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.borderDefault),
                                  ),
                                  child: Icon(_methodIcon(m.metode), size: 16, color: AppColors.textSecondary),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.metode,
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                      ),
                                      Text(
                                        '${m.jumlahTransaksi} transaksi · ${formatRupiahCompact(m.totalNominal)}',
                                        style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${m.persentase}%',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (m.persentase / 100).clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: AppColors.bgMuted,
                                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.actionPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_fastestInsight.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.actionPrimarySubtle,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.info, size: 15, color: AppColors.actionPrimary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _fastestInsight,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.actionPrimaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Pendapatan per Paket Table (matches Figma Image 13)
            WayconetCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pendapatan per paket',
                                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _periodLabel(_selectedPeriode),
                                style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() => _showBillDetails = !_showBillDetails),
                          icon: Icon(_showBillDetails ? LucideIcons.chevronUp : LucideIcons.receiptText, size: 15),
                          label: Text(_showBillDetails ? 'Tutup rincian tagihan' : 'Lihat rincian (${filteredDetails.length})'),
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 780),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                            decoration: const BoxDecoration(
                              color: AppColors.bgSubtle,
                              border: Border.symmetric(horizontal: BorderSide(color: AppColors.borderDefault)),
                            ),
                            child: const Row(
                              children: [
                                SizedBox(width: 190, child: _FinTh('PAKET')),
                                SizedBox(width: 90, child: _FinTh('PELANGGAN', right: true)),
                                SizedBox(width: 120, child: _FinTh('TARIF / BULAN', right: true)),
                                SizedBox(width: 135, child: _FinTh('TAGIHAN', right: true)),
                                SizedBox(width: 135, child: _FinTh('TERBAYAR', right: true)),
                                SizedBox(width: 135, child: _FinTh('LUNAS', right: true)),
                              ],
                            ),
                          ),
                          ...filteredPackages.map(
                            (p) => Container(
                              decoration: const BoxDecoration(
                                border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                              ),
                              child: WayconetHoverTile(
                                showBorder: false,
                                radius: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 190,
                                      child: Text(p.namaPaket, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                    ),
                                    SizedBox(
                                      width: 90,
                                      child: Text('${p.jumlahPelanggan}', textAlign: TextAlign.right, style: AppTextStyles.tabular),
                                    ),
                                    SizedBox(
                                      width: 120,
                                      child: Text(
                                        formatRupiah(p.tarifBulan),
                                        textAlign: TextAlign.right,
                                        style: AppTextStyles.tabular.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w400),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 135,
                                      child: Text(formatRupiah(p.totalTagihan), textAlign: TextAlign.right, style: AppTextStyles.tabular),
                                    ),
                                    SizedBox(
                                      width: 135,
                                      child: Text(
                                        formatRupiah(p.totalTerbayar),
                                        textAlign: TextAlign.right,
                                        style: AppTextStyles.tabular.copyWith(fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 135,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          SizedBox(
                                            width: 58,
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(AppRadius.pill),
                                              child: LinearProgressIndicator(
                                                value: (p.persenLunas / 100).clamp(0.0, 1.0),
                                                minHeight: 5,
                                                backgroundColor: AppColors.bgMuted,
                                                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.successDot),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${p.persenLunas.toStringAsFixed(1).replaceAll('.', ',')}%',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                              fontFeatures: AppTextStyles.tabularFeatures,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Total Row
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            color: AppColors.bgSubtle,
                            child: Row(
                              children: [
                                const SizedBox(
                                  width: 190,
                                  child: Text('Total', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                ),
                                SizedBox(
                                  width: 90,
                                  child: Text('$totalPelPkg', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                ),
                                const SizedBox(width: 120),
                                SizedBox(
                                  width: 135,
                                  child: Text(formatRupiah(totalTagPkg), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                ),
                                SizedBox(
                                  width: 135,
                                  child: Text(formatRupiah(totalBayPkg), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                ),
                                SizedBox(
                                  width: 135,
                                  child: Text(
                                    '${totalLunasPct.toStringAsFixed(1).replaceAll('.', ',')}%',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_showBillDetails) ...[
              const SizedBox(height: 18),
              WayconetCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rincian Tagihan & Transaksi Pelanggan',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(AppColors.bgSubtle),
                        columns: const [
                          DataColumn(label: Text('Periode')),
                          DataColumn(label: Text('Pelanggan')),
                          DataColumn(label: Text('Wilayah')),
                          DataColumn(label: Text('Paket')),
                          DataColumn(label: Text('Nominal')),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('Metode')),
                        ],
                        rows: filteredDetails
                            .take(25)
                            .map(
                              (b) => DataRow(
                                cells: [
                                  DataCell(Text(b.periode)),
                                  DataCell(Text(b.namaPelanggan, style: const TextStyle(fontWeight: FontWeight.w600))),
                                  DataCell(Text(b.namaWilayah)),
                                  DataCell(Text(b.namaPaket)),
                                  DataCell(Text(formatRupiah(b.jumlah))),
                                  DataCell(StatusBadge(label: b.status)),
                                  DataCell(Text(b.metodeBayarTerakhir ?? '—')),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FinTh extends StatelessWidget {
  final String text;
  final bool right;
  const _FinTh(this.text, {this.right = false});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: AppTextStyles.tableHeader,
    );
  }
}
