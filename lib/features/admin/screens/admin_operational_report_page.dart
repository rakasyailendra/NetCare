import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';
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

/// Laporan Operasional (4 KPIs + Weekly Line Chart + Category Bar Chart + Technician Table).
class AdminOperationalReportPage extends ConsumerStatefulWidget {
  const AdminOperationalReportPage({super.key});

  @override
  ConsumerState<AdminOperationalReportPage> createState() =>
      _AdminOperationalReportPageState();
}

class _AdminOperationalReportPageState
    extends ConsumerState<AdminOperationalReportPage> {
  String _selectedPeriode = DateFormat('yyyy-MM').format(DateTime.now());
  int? _wilayahId;
  bool _loading = true;
  bool _exporting = false;
  bool _showAllTechs = false;

  List<WilayahModel> _wilayahList = [];

  int _tiketSelesai = 0;
  int _tiketSelesaiPrev = 0;
  double _tiketSelesaiDeltaPct = 0;
  double _dalamSlaPct = 0;
  int _melewatiSlaCount = 0;
  double _avgRespMin = 0;
  double _respDeltaMin = 0;
  double _kehadiranPct = 0;
  double _kehadiranDeltaPoin = 0;

  double _targetRespMin = 45;
  List<WeeklyResponsePoint> _weeklyPoints = [];
  String _prevMonthShort = 'Prev';
  String _currMonthShort = 'Curr';
  List<TicketCategoryCompare> _categories = [];
  List<TechnicianPerformanceModel> _kinerja = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final wRes = await ref.read(dioProvider).get('/wilayah');
      _wilayahList = (wRes.data['data'] as List? ?? [])
          .map((e) => WilayahModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {}
    await _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{};
      if (_selectedPeriode.isNotEmpty) params['periode'] = _selectedPeriode;
      if (_wilayahId != null) params['wilayah_id'] = _wilayahId;

      final res = await ref
          .read(dioProvider)
          .get('/reports/operational', queryParameters: params);
      final data = res.data['data'] as Map<String, dynamic>;
      final kpi = data['kpi'] as Map<String, dynamic>? ?? {};
      final weekly =
          data['response_time_mingguan'] as Map<String, dynamic>? ?? {};
      final catObj = data['tiket_per_kategori'] as Map<String, dynamic>? ?? {};

      setState(() {
        _tiketSelesai = (kpi['tiket_selesai'] as num?)?.toInt() ?? 0;
        _tiketSelesaiPrev = (kpi['tiket_selesai_prev'] as num?)?.toInt() ?? 0;
        _tiketSelesaiDeltaPct =
            (kpi['tiket_selesai_delta_pct'] as num?)?.toDouble() ?? 0;
        _dalamSlaPct = (kpi['dalam_sla_persen'] as num?)?.toDouble() ?? 0;
        _melewatiSlaCount = (kpi['melewati_sla_count'] as num?)?.toInt() ?? 0;
        _avgRespMin = (kpi['response_time_minutes'] as num?)?.toDouble() ?? 0;
        _respDeltaMin =
            (kpi['response_time_delta_minutes'] as num?)?.toDouble() ?? 0;
        _kehadiranPct =
            (kpi['kehadiran_teknisi_persen'] as num?)?.toDouble() ?? 0;
        _kehadiranDeltaPoin =
            (kpi['kehadiran_delta_poin'] as num?)?.toDouble() ?? 0;

        _targetRespMin = (weekly['target_menit'] as num?)?.toDouble() ?? 45;
        _weeklyPoints = (weekly['points'] as List? ?? [])
            .map((e) => WeeklyResponsePoint.fromJson(e as Map<String, dynamic>))
            .toList();

        _prevMonthShort = (catObj['prev_label'] ?? 'Prev').toString();
        _currMonthShort = (catObj['curr_label'] ?? 'Curr').toString();
        _categories = (catObj['items'] as List? ?? [])
            .map(
              (e) => TicketCategoryCompare.fromJson(e as Map<String, dynamic>),
            )
            .toList();

        _kinerja = (data['kinerja_teknisi'] as List? ?? [])
            .map(
              (e) => TechnicianPerformanceModel.fromJson(
                e as Map<String, dynamic>,
              ),
            )
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
    }
  }

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final params = <String, dynamic>{'format': format};
      if (_selectedPeriode.isNotEmpty) params['periode'] = _selectedPeriode;
      if (_wilayahId != null) params['wilayah_id'] = _wilayahId;

      final res = await ref.read(dioProvider).get<List<int>>(
            '/reports/operational/export',
            queryParameters: params,
            options: Options(responseType: ResponseType.bytes),
          );
      final isPdf = format == 'pdf';
      final msg = await downloadExportFile(
        bytes: Uint8List.fromList(res.data ?? <int>[]),
        filename:
            'laporan-operasional-${_selectedPeriode.isEmpty ? "semua" : _selectedPeriode}.${isPdf ? "pdf" : "csv"}',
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

  String _formatPeriodLabel(String ym) {
    if (ym.isEmpty) return 'Semua periode';
    final dt = DateTime.tryParse('$ym-01');
    if (dt == null) return ym;
    try {
      return DateFormat('MMMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return ym;
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final periods = [
      ...List.generate(
        6,
        (i) => DateFormat('yyyy-MM').format(DateTime(now.year, now.month - i, 1)),
      ),
      '',
    ];

    final prevPeriodLabel = _selectedPeriode.isNotEmpty
        ? _formatPeriodLabel(
            DateFormat('yyyy-MM').format(
              DateTime(
                DateTime.parse('$_selectedPeriode-01').year,
                DateTime.parse('$_selectedPeriode-01').month - 1,
                1,
              ),
            ),
          )
        : 'Bulan sebelumnya';

    final visibleKinerja = _showAllTechs ? _kinerja : _kinerja.take(5).toList();

    return RefreshIndicator(
      onRefresh: _loadReport,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Laporan Operasional',
            subtitle:
                'Kinerja layanan dan kehadiran teknisi. Data diperbarui setiap kali tiket atau absensi berubah.',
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
          const SizedBox(height: 18),

          // Filter Toolbar
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 196,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedPeriode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.calendar, size: 15),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: periods
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(
                            _formatPeriodLabel(p),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() => _selectedPeriode = v ?? '');
                    _loadReport();
                  },
                ),
              ),
              SizedBox(
                width: 186,
                child: DropdownButtonFormField<int?>(
                  initialValue: _wilayahId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.mapPin, size: 15),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child:
                          Text('Semua wilayah', style: TextStyle(fontSize: 13)),
                    ),
                    ..._wilayahList.map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          w.namaWilayah,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _wilayahId = v);
                    _loadReport();
                  },
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.borderDefault),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.slidersHorizontal,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'vs $prevPeriodLabel',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (_loading) ...[
            const WayconetSkeletonGrid(count: 4),
            const SizedBox(height: 18),
            const WayconetSkeletonList(itemCount: 3, itemHeight: 110),
          ] else ...[
            // 4 KPI Cards Row
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 960
                    ? 4
                    : (constraints.maxWidth > 540 ? 2 : 1);
                final w = (constraints.maxWidth - (cols - 1) * 14) / cols;
                final respBetter = _respDeltaMin <= 0;
                final attBetter = _kehadiranDeltaPoin >= 0;

                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Tiket selesai',
                        value: '$_tiketSelesai',
                        subtitle:
                            '${_tiketSelesaiDeltaPct >= 0 ? "↗ +" : "↘ "}${_tiketSelesaiDeltaPct.toStringAsFixed(0)}% dari $_prevMonthShort ($_tiketSelesaiPrev)',
                        subtitleColor: _tiketSelesaiDeltaPct >= 0
                            ? AppColors.success
                            : AppColors.danger,
                        icon: LucideIcons.circleCheck,
                        accentColor: AppColors.success,
                        accentBg: AppColors.successBg,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Selesai dalam SLA',
                        value: _dalamSlaPct.toStringAsFixed(1).replaceAll('.', ','),
                        valueSuffix: '%',
                        subtitle:
                            'Target 90% · $_melewatiSlaCount tiket melewati SLA',
                        icon: LucideIcons.clock,
                        accentColor: AppColors.actionPrimary,
                        accentBg: AppColors.actionPrimarySubtle,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Response time rata-rata',
                        value: _avgRespMin.toStringAsFixed(0),
                        valueSuffix: 'mnt',
                        subtitle:
                            '${respBetter ? "↘" : "↗"} ${_respDeltaMin.abs().toStringAsFixed(0)} mnt ${respBetter ? "lebih cepat" : "lebih lambat"} dari $_prevMonthShort',
                        subtitleColor:
                            respBetter ? AppColors.success : AppColors.danger,
                        icon: LucideIcons.gauge,
                        accentColor: AppColors.warning,
                        accentBg: AppColors.warningBg,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: StatMetricCard(
                        title: 'Kehadiran teknisi',
                        value: _kehadiranPct.toStringAsFixed(1).replaceAll('.', ','),
                        valueSuffix: '%',
                        subtitle:
                            '${attBetter ? "↗ +" : "↘ "}${_kehadiranDeltaPoin.toStringAsFixed(1).replaceAll('.', ',')} poin dari $_prevMonthShort',
                        subtitleColor:
                            attBetter ? AppColors.success : AppColors.danger,
                        icon: LucideIcons.users,
                        accentColor: AppColors.info,
                        accentBg: AppColors.infoBg,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // 2 Charts Side-by-Side
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 860;
                final lineCard = _buildWeeklyResponseChart();
                final barCard = _buildCategoryBarChart();

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 60, child: lineCard),
                      const SizedBox(width: 16),
                      Expanded(flex: 40, child: barCard),
                    ],
                  );
                }
                return Column(
                  children: [
                    lineCard,
                    const SizedBox(height: 16),
                    barCard,
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // Kinerja per Teknisi Table
            _buildTechnicianPerformanceTable(visibleKinerja),
          ],
        ],
      ),
    );
  }

  Widget _buildWeeklyResponseChart() {
    double maxY = 75;
    double minY = 20;
    for (final p in _weeklyPoints) {
      if (p.avgMinutes + 10 > maxY) maxY = (p.avgMinutes + 12).ceilToDouble();
      if (p.avgMinutes - 10 < minY) {
        minY = (p.avgMinutes - 10).floorToDouble().clamp(0, 30);
      }
    }

    return WayconetCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Response time per minggu',
                    style: AppTextStyles.sectionTitle,
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Rata-rata menit dari tiket dibuat sampai teknisi tiba',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.textTertiary),
                  ),
                ],
              ),
              Wrap(
                spacing: 12,
                children: [
                  const _ChartLegend(
                    color: AppColors.actionPrimary,
                    label: 'Response time',
                  ),
                  _ChartLegend(
                    color: AppColors.warningDot,
                    label: 'Target ${_targetRespMin.toInt()} mnt',
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 230,
            child: _weeklyPoints.isEmpty
                ? const EmptyStateView(message: 'Belum ada data tren mingguan.')
                : LineChart(
                    LineChartData(
                      minY: minY,
                      maxY: maxY,
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) => AppColors.bgInverse,
                          getTooltipItems: (spots) => spots
                              .map(
                                (s) => LineTooltipItem(
                                  '${s.y.toStringAsFixed(0)} mnt',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: AppTextStyles.tabularFeatures,
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: AppColors.borderSubtle,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: _targetRespMin,
                            color: AppColors.warningDot,
                            strokeWidth: 1.5,
                            dashArray: [5, 4],
                            label: HorizontalLineLabel(
                              show: true,
                              alignment: Alignment.topLeft,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warning,
                                fontFeatures: AppTextStyles.tabularFeatures,
                              ),
                              labelResolver: (_) =>
                                  'Target ${_targetRespMin.toInt()} mnt',
                            ),
                          ),
                        ],
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            getTitlesWidget: (v, _) => Text(
                              '${v.toInt()}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textTertiary,
                                fontFeatures: AppTextStyles.tabularFeatures,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (v, _) {
                              final i = v.toInt();
                              if (i < 0 || i >= _weeklyPoints.length) {
                                return const SizedBox();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _weeklyPoints[i].label,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(
                            _weeklyPoints.length,
                            (i) => FlSpot(
                              i.toDouble(),
                              _weeklyPoints[i].avgMinutes,
                            ),
                          ),
                          isCurved: true,
                          curveSmoothness: 0.25,
                          color: AppColors.actionPrimary,
                          barWidth: 2.5,
                          dotData: FlDotData(
                            show: true,
                            checkToShowDot: (spot, bar) =>
                                spot.x == (_weeklyPoints.length - 1).toDouble(),
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            color:
                                AppColors.actionPrimary.withValues(alpha: 0.06),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBarChart() {
    double maxY = 10;
    for (final c in _categories) {
      if (c.sebelumnya > maxY) maxY = c.sebelumnya.toDouble();
      if (c.saatIni > maxY) maxY = c.saatIni.toDouble();
    }
    maxY = (maxY * 1.25).ceilToDouble();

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
                      'Tiket per kategori',
                      style: AppTextStyles.sectionTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_prevMonthShort vs $_currMonthShort',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              _ChartLegend(
                color: const Color(0xFF9ACBD4),
                label: _prevMonthShort,
              ),
              const SizedBox(width: 10),
              _ChartLegend(
                color: AppColors.actionPrimary,
                label: _currMonthShort,
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 230,
            child: _categories.isEmpty
                ? const EmptyStateView(
                    message: 'Belum ada data kategori tiket.',
                  )
                : BarChart(
                    BarChartData(
                      maxY: maxY,
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => AppColors.bgInverse,
                          getTooltipItem: (group, groupIdx, rod, rodIdx) =>
                              BarTooltipItem(
                            '${rod.toY.toInt()} tiket',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AppTextStyles.tabularFeatures,
                            ),
                          ),
                        ),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: AppColors.borderSubtle,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (v, _) => Text(
                              '${v.toInt()}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textTertiary,
                                fontFeatures: AppTextStyles.tabularFeatures,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) {
                              final i = v.toInt();
                              if (i < 0 || i >= _categories.length) {
                                return const SizedBox();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _categories[i].kategori,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(_categories.length, (i) {
                        final c = _categories[i];
                        return BarChartGroupData(
                          x: i,
                          barsSpace: 4,
                          barRods: [
                            BarChartRodData(
                              toY: c.sebelumnya.toDouble(),
                              color: const Color(0xFF9ACBD4),
                              width: 12,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                            BarChartRodData(
                              toY: c.saatIni.toDouble(),
                              color: AppColors.actionPrimary,
                              width: 12,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTechnicianPerformanceTable(
    List<TechnicianPerformanceModel> rows,
  ) {
    return WayconetCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kinerja per teknisi',
                        style: AppTextStyles.sectionTitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatPeriodLabel(_selectedPeriode)} · diurutkan dari tiket selesai terbanyak',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_kinerja.length > 5)
                  TextButton(
                    onPressed: () =>
                        setState(() => _showAllTechs = !_showAllTechs),
                    child: Text(
                      _showAllTechs ? 'Ringkas' : 'Lihat ${_kinerja.length} teknisi',
                    ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 11,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.bgSubtle,
                      border: Border.symmetric(
                        horizontal: BorderSide(color: AppColors.borderDefault),
                      ),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(width: 240, child: _OpTh('TEKNISI')),
                        SizedBox(
                          width: 110,
                          child: _OpTh('TIKET SELESAI', right: true),
                        ),
                        SizedBox(
                          width: 150,
                          child: _OpTh('RATA-RATA SELESAI', right: true),
                        ),
                        SizedBox(
                          width: 105,
                          child: _OpTh('DALAM SLA', right: true),
                        ),
                        SizedBox(
                          width: 105,
                          child: _OpTh('KEHADIRAN', right: true),
                        ),
                        SizedBox(
                          width: 95,
                          child: _OpTh('TERLAMBAT', right: true),
                        ),
                      ],
                    ),
                  ),
                  ...rows.map((k) {
                    final slaKey = k.dalamSlaPersen >= 93
                        ? 'valid'
                        : (k.dalamSlaPersen >= 88 ? 'menunggu' : 'ditolak');
                    return Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.borderSubtle),
                        ),
                      ),
                      child: WayconetHoverTile(
                        showBorder: false,
                        radius: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 240,
                              child: Row(
                                children: [
                                  InitialsAvatar(name: k.namaTeknisi, radius: 15),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          k.namaTeknisi,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          k.wilayah,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: Text(
                                '${k.tiketSelesai}',
                                textAlign: TextAlign.right,
                                style: AppTextStyles.tabular.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 150,
                              child: Text(
                                '${k.avgResolutionMinutes.toStringAsFixed(0)} mnt',
                                textAlign: TextAlign.right,
                                style: AppTextStyles.tabular,
                              ),
                            ),
                            SizedBox(
                              width: 105,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: StatusBadge(
                                  label:
                                      '${k.dalamSlaPersen.toStringAsFixed(0)}%',
                                  semanticKey: slaKey,
                                  showDot: false,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 105,
                              child: Text(
                                '${k.kehadiranPersen.toStringAsFixed(0)}%',
                                textAlign: TextAlign.right,
                                style: AppTextStyles.tabular,
                              ),
                            ),
                            SizedBox(
                              width: 95,
                              child: Text(
                                '${k.terlambatKali} kali',
                                textAlign: TextAlign.right,
                                style: AppTextStyles.tabular.copyWith(
                                  fontWeight: k.terlambatKali >= 3
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: k.terlambatKali >= 3
                                      ? AppColors.warning
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;
  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2.5),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _OpTh extends StatelessWidget {
  final String text;
  final bool right;
  const _OpTh(this.text, {this.right = false});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: AppTextStyles.tableHeader,
    );
  }
}
