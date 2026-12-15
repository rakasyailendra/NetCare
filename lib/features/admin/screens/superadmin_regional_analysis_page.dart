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

/// Matches Figma Image 14: Analisis per Daerah (Metric Tabs + Choropleth District Map + Temuan Bulan Ini + Regional Table).
class SuperadminRegionalAnalysisPage extends ConsumerStatefulWidget {
  const SuperadminRegionalAnalysisPage({super.key});

  @override
  ConsumerState<SuperadminRegionalAnalysisPage> createState() =>
      _SuperadminRegionalAnalysisPageState();
}

class _SuperadminRegionalAnalysisPageState
    extends ConsumerState<SuperadminRegionalAnalysisPage> {
  String _metric = 'gangguan'; // gangguan | response | tunggakan | churn
  String _periode = '';
  bool _loading = true;
  bool _exporting = false;
  String? _selectedRegionName;

  List<RegionalAnalysisItem> _items = [];
  List<RegionalInsightItem> _insights = [];

  @override
  void initState() {
    super.initState();
    _loadRegional();
  }

  Future<void> _loadRegional() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{};
      if (_periode.isNotEmpty) params['periode'] = _periode;

      final res = await ref.read(dioProvider).get('/reports/regional', queryParameters: params);
      final data = res.data['data'] as Map<String, dynamic>;
      setState(() {
        _items = (data['wilayah'] as List? ?? [])
            .map((e) => RegionalAnalysisItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _insights = (data['temuan_bulan_ini'] as List? ?? [])
            .map((e) => RegionalInsightItem.fromJson(e as Map<String, dynamic>))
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

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final params = <String, dynamic>{};
      if (_periode.isNotEmpty) params['periode'] = _periode;
      final res = await ref.read(dioProvider).get<List<int>>(
        '/reports/regional/export',
        queryParameters: params,
        options: Options(responseType: ResponseType.bytes),
      );
      final msg = await downloadExportFile(
        bytes: Uint8List.fromList(res.data ?? <int>[]),
        filename: 'analisis-daerah-${_periode.isEmpty ? "semua" : _periode}.csv',
        mimeType: 'text/csv; charset=utf-8',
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

  double _metricValue(RegionalAnalysisItem item) {
    return switch (_metric) {
      'response' => item.avgResponseTimeMinutes.toDouble(),
      'tunggakan' => item.totalTunggakan,
      'churn' => item.churnRate,
      _ => item.gangguanPer100,
    };
  }

  String _metricTitle() {
    return switch (_metric) {
      'response' => 'Response time rata-rata',
      'tunggakan' => 'Total tunggakan per wilayah',
      'churn' => 'Churn rate pelanggan',
      _ => 'Gangguan per 100 pelanggan',
    };
  }

  Color _shadeForIntensity(double normalized) {
    final t = normalized.clamp(0.0, 1.0);
    if (t >= 0.78) return const Color(0xFF4F93A0);
    if (t >= 0.52) return const Color(0xFF7CB4BE);
    if (t >= 0.28) return const Color(0xFFAAD2DA);
    return const Color(0xFFD5E9ED);
  }

  String _periodLabel(String ym) {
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
      '',
      ...List.generate(6, (i) => DateFormat('yyyy-MM').format(DateTime(now.year, now.month - i, 1))),
    ];

    double minVal = double.infinity;
    double maxVal = 0.001;
    for (final it in _items) {
      final v = _metricValue(it);
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    if (minVal == double.infinity) minVal = 0;

    return RefreshIndicator(
      onRefresh: _loadRegional,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Analisis per Daerah',
            subtitle: 'Bandingkan beban gangguan, kecepatan respons, dan tunggakan antar wilayah layanan.',
            trailing: OutlinedButton.icon(
              onPressed: _exporting ? null : _export,
              icon: const Icon(LucideIcons.download, size: 15),
              label: Text(_exporting ? 'Mengekspor...' : 'Export'),
            ),
          ),
          const SizedBox(height: 16),

          // Metric Switcher Tabs + Period Selector
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.bgMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  spacing: 2,
                  children: [
                    _MetricTab(
                      label: 'Gangguan per 100 pelanggan',
                      active: _metric == 'gangguan',
                      onTap: () => setState(() => _metric = 'gangguan'),
                    ),
                    _MetricTab(
                      label: 'Response time',
                      active: _metric == 'response',
                      onTap: () => setState(() => _metric = 'response'),
                    ),
                    _MetricTab(
                      label: 'Tunggakan',
                      active: _metric == 'tunggakan',
                      onTap: () => setState(() => _metric = 'tunggakan'),
                    ),
                    _MetricTab(
                      label: 'Churn',
                      active: _metric == 'churn',
                      onTap: () => setState(() => _metric = 'churn'),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<String>(
                  initialValue: _periode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.calendar, size: 15),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: periods
                      .map((p) => DropdownMenuItem(value: p, child: Text(_periodLabel(p), style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _periode = v ?? '');
                    _loadRegional();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (_loading)
            const WayconetSkeletonList(itemCount: 4, itemHeight: 92)
          else ...[
            // Top Row: Choropleth Map (62%) + Temuan Bulan Ini (38%)
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 880;
                final mapCard = _buildChoroplethCard(minVal, maxVal);
                final insightCard = _buildInsightsCard();

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 62, child: mapCard),
                      const SizedBox(width: 16),
                      Expanded(flex: 38, child: insightCard),
                    ],
                  );
                }
                return Column(
                  children: [
                    mapCard,
                    const SizedBox(height: 16),
                    insightCard,
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // Bottom Regional Comparison Table
            _buildRegionalTable(minVal, maxVal),
          ],
        ],
      ),
    );
  }

  Widget _buildChoroplethCard(double minVal, double maxVal) {
    final mapByRegion = {for (final it in _items) it.namaWilayah.toUpperCase(): it};

    Color colorFor(String name) {
      final item = mapByRegion[name.toUpperCase()];
      if (item == null) return const Color(0xFFD5E9ED);
      final norm = maxVal > minVal ? (_metricValue(item) - minVal) / (maxVal - minVal) : 0.5;
      return _shadeForIntensity(norm);
    }

    String legendMin = _metric == 'tunggakan' ? formatRupiahCompact(minVal) : minVal.toStringAsFixed(0);
    String legendMax = _metric == 'tunggakan' ? formatRupiahCompact(maxVal) : maxVal.toStringAsFixed(0);

    Widget districtCell(String name, {int flex = 1, double height = 104}) {
      final isSel = _selectedRegionName?.toUpperCase() == name.toUpperCase();
      final item = mapByRegion[name.toUpperCase()];
      return Expanded(
        flex: flex,
        child: InkWell(
          onTap: () => setState(() => _selectedRegionName = isSel ? null : name),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: height,
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorFor(name),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isSel ? AppColors.actionPrimary : Colors.white,
                width: isSel ? 2.5 : 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  name.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF17454F),
                    letterSpacing: 0.4,
                  ),
                ),
                if (item != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    switch (_metric) {
                      'response' => '${item.avgResponseTimeMinutes} mnt',
                      'tunggakan' => formatRupiahCompact(item.totalTunggakan),
                      'churn' => '${item.churnRate.toStringAsFixed(1)}%',
                      _ => '${item.gangguanPer100.toStringAsFixed(1)} / 100',
                    },
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0E3C45),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return WayconetCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_metricTitle(), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  Text(
                    '${_periodLabel(_periode)} · warna lebih gelap = nilai lebih tinggi',
                    style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(legendMin, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                  const SizedBox(width: 6),
                  for (final c in const [
                    Color(0xFFD5E9ED),
                    Color(0xFFAAD2DA),
                    Color(0xFF7CB4BE),
                    Color(0xFF4F93A0),
                  ])
                    Container(width: 18, height: 10, color: c),
                  const SizedBox(width: 6),
                  Text(legendMax, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Stylized Interactive District Choropleth Grid (matching Figma Image 14 Surabaya Timur geography!)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              color: const Color(0xFFEAF3F5),
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  Row(
                    children: [
                      districtCell('Wonokromo', flex: 32, height: 132),
                      Expanded(
                        flex: 68,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                districtCell('Tenggilis Mejoyo', flex: 50, height: 64),
                                districtCell('Sukolilo', flex: 50, height: 64),
                              ],
                            ),
                            Row(
                              children: [
                                districtCell('Medokan Ayu', flex: 100, height: 64),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      districtCell('Gunung Anyar', flex: 55, height: 110),
                      districtCell('Rungkut', flex: 45, height: 110),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightsCard() {
    return WayconetCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Temuan bulan ini',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          if (_insights.isEmpty)
            const EmptyStateView(message: 'Belum ada temuan analitik.')
          else
            ..._insights.map((ins) {
              final isDanger = ins.tipe == 'danger';
              final isSuccess = ins.tipe == 'success';
              final bg = isDanger
                  ? AppColors.dangerBg.withValues(alpha: 0.65)
                  : (isSuccess ? AppColors.successBg : AppColors.bgSubtle);
              final border = isDanger
                  ? AppColors.danger.withValues(alpha: 0.2)
                  : (isSuccess ? AppColors.success.withValues(alpha: 0.2) : AppColors.borderDefault);
              final titleColor = isDanger
                  ? AppColors.danger
                  : (isSuccess ? AppColors.success : AppColors.textPrimary);
              final icon = isDanger
                  ? LucideIcons.trendingUp
                  : (isSuccess ? LucideIcons.trendingDown : LucideIcons.users);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 16, color: titleColor),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            ins.judul,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ins.deskripsi,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDanger
                            ? AppColors.danger.withValues(alpha: 0.9)
                            : (isSuccess ? AppColors.success : AppColors.textSecondary),
                        height: 1.42,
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

  Widget _buildRegionalTable(double minVal, double maxVal) {
    final maxPer100 = _items.fold<double>(1.0, (m, i) => i.gangguanPer100 > m ? i.gangguanPer100 : m);

    return WayconetCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 860),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                  border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
                ),
                child: const Row(
                  children: [
                    SizedBox(width: 185, child: _RegTh('WILAYAH')),
                    SizedBox(width: 90, child: _RegTh('PELANGGAN', right: true)),
                    SizedBox(width: 85, child: _RegTh('GANGGUAN', right: true)),
                    SizedBox(width: 155, child: _RegTh('PER 100 PELANGGAN', right: true)),
                    SizedBox(width: 110, child: _RegTh('RESPONSE TIME', right: true)),
                    SizedBox(width: 110, child: _RegTh('TUNGGAKAN', right: true)),
                    SizedBox(width: 75, child: _RegTh('CHURN', right: true)),
                    SizedBox(width: 70, child: _RegTh('TEKNISI', right: true)),
                  ],
                ),
              ),
              ..._items.map((w) {
                final norm = maxVal > minVal ? (_metricValue(w) - minVal) / (maxVal - minVal) : 0.5;
                final isSel = _selectedRegionName?.toUpperCase() == w.namaWilayah.toUpperCase();
                return Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                  ),
                  child: WayconetHoverTile(
                    showBorder: false,
                    radius: 0,
                    selected: isSel,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                    onTap: () => setState(() => _selectedRegionName = isSel ? null : w.namaWilayah),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 185,
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: _shadeForIntensity(norm),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  w.namaWilayah,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 90,
                          child: Text('${w.totalPelanggan}', textAlign: TextAlign.right, style: AppTextStyles.tabular),
                        ),
                        SizedBox(
                          width: 85,
                          child: Text('${w.jumlahGangguan}', textAlign: TextAlign.right, style: AppTextStyles.tabular),
                        ),
                        SizedBox(
                          width: 155,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              SizedBox(
                                width: 72,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                  child: LinearProgressIndicator(
                                    value: (w.gangguanPer100 / maxPer100).clamp(0.0, 1.0),
                                    minHeight: 5,
                                    backgroundColor: AppColors.bgMuted,
                                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.actionPrimary),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 38,
                                child: Text(
                                  w.gangguanPer100.toStringAsFixed(1).replaceAll('.', ','),
                                  textAlign: TextAlign.right,
                                  style: AppTextStyles.tabular.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            '${w.avgResponseTimeMinutes} mnt',
                            textAlign: TextAlign.right,
                            style: AppTextStyles.tabular.copyWith(
                              fontWeight: w.avgResponseTimeMinutes > 45 ? FontWeight.w600 : FontWeight.w400,
                              color: w.avgResponseTimeMinutes > 45 ? AppColors.danger : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            formatRupiahCompact(w.totalTunggakan),
                            textAlign: TextAlign.right,
                            style: AppTextStyles.tabular,
                          ),
                        ),
                        SizedBox(
                          width: 75,
                          child: Text(
                            '${w.churnRate.toStringAsFixed(1).replaceAll('.', ',')}%',
                            textAlign: TextAlign.right,
                            style: AppTextStyles.tabular.copyWith(
                              fontWeight: w.churnRate >= 15 ? FontWeight.w600 : FontWeight.w400,
                              color: w.churnRate >= 15 ? AppColors.danger : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 70,
                          child: Text('${w.jumlahTeknisi}', textAlign: TextAlign.right, style: AppTextStyles.tabular),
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
    );
  }
}

class _MetricTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _MetricTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.bgSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: active ? AppShadows.card : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _RegTh extends StatelessWidget {
  final String text;
  final bool right;
  const _RegTh(this.text, {this.right = false});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: AppTextStyles.tableHeader,
    );
  }
}
