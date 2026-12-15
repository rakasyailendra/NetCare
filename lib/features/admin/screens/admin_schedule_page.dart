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

/// Matches Figma Image 8: Shift & Jadwal Weekly Matrix + Copy Previous Week + Conflict Banner + Master Shift/Wilayah Manager.
class AdminSchedulePage extends ConsumerStatefulWidget {
  const AdminSchedulePage({super.key});

  @override
  ConsumerState<AdminSchedulePage> createState() => _AdminSchedulePageState();
}

class _AdminSchedulePageState extends ConsumerState<AdminSchedulePage> {
  late DateTime _weekStart;
  int? _wilayahFilter;
  String _viewMode = 'minggu'; // minggu | bulan
  bool _showAllTechs = false;
  bool _loading = true;
  bool _copying = false;

  List<ScheduleModel> _schedules = [];
  List<LeaveRequestModel> _leaves = [];
  List<ScheduleConflictModel> _conflicts = [];
  List<ShiftModel> _shifts = [];
  List<WilayahModel> _wilayah = [];
  List<TechnicianAvailableModel> _technicians = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _weekStart = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final dio = ref.read(dioProvider);
      final fmt = DateFormat('yyyy-MM-dd');
      final start = _viewMode == 'minggu'
          ? _weekStart
          : DateTime(_weekStart.year, _weekStart.month, 1);
      final end = _viewMode == 'minggu'
          ? _weekStart.add(const Duration(days: 6))
          : DateTime(_weekStart.year, _weekStart.month + 1, 0);

      final schedParams = <String, dynamic>{
        'start_date': fmt.format(start),
        'end_date': fmt.format(end),
      };
      if (_wilayahFilter != null) schedParams['wilayah_id'] = _wilayahFilter;

      final res = await Future.wait([
        dio.get('/schedules', queryParameters: schedParams),
        dio.get('/shifts'),
        dio.get('/wilayah'),
        dio.get('/technicians/available'),
      ]);

      final schedJson = res[0].data as Map<String, dynamic>;
      setState(() {
        _schedules = (schedJson['data'] as List? ?? [])
            .map((e) => ScheduleModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _leaves = (schedJson['leaves'] as List? ?? [])
            .map((e) => LeaveRequestModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _conflicts = (schedJson['conflicts'] as List? ?? [])
            .map((e) => ScheduleConflictModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _shifts = (res[1].data['data'] as List? ?? [])
            .map((e) => ShiftModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _wilayah = (res[2].data['data'] as List? ?? [])
            .map((e) => WilayahModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _technicians = (res[3].data['data'] as List? ?? [])
            .map((e) => TechnicianAvailableModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
    }
  }

  Future<void> _copyPreviousWeek() async {
    setState(() => _copying = true);
    try {
      final res = await ref.read(dioProvider).post('/schedules/copy-previous-week', data: {
        'week_start': DateFormat('yyyy-MM-dd').format(_weekStart),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(res.data['message']?.toString() ?? 'Jadwal berhasil disalin.'),
          ),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _openScheduleForm({
    ScheduleModel? existing,
    int? preselectTekId,
    DateTime? preselectDate,
  }) async {
    if (_technicians.isEmpty || _shifts.isEmpty || _wilayah.isEmpty) return;
    int selectedTek = existing?.idTeknisi ?? preselectTekId ?? _technicians.first.id;
    int selectedShift = existing?.idShift ?? _shifts.first.id;
    int selectedWilayah = existing?.idWilayah ??
        _technicians.where((t) => t.id == selectedTek).firstOrNull?.wilayahDefaultId ??
        _wilayah.first.id;
    DateTime selectedDate = existing != null
        ? (DateTime.tryParse(existing.tanggal) ?? DateTime.now())
        : (preselectDate ?? DateTime.now());
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WayconetDialogHeader(
                    title: existing == null ? 'Tambah Jadwal Kerja' : 'Ubah Jadwal Kerja',
                    icon: LucideIcons.calendarDays,
                    onClose: saving ? null : () => Navigator.pop(ctx),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: selectedTek,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Teknisi'),
                    items: _technicians
                        .map((t) => DropdownMenuItem(value: t.id, child: Text('${t.nama} (${t.kodeTeknisi})')))
                        .toList(),
                    onChanged: (v) => setDlg(() => selectedTek = v!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedShift,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Shift'),
                    items: _shifts
                        .map((s) => DropdownMenuItem(
                              value: s.id,
                              child: Text('${s.namaShift} (${s.jamMulaiShort}–${s.jamSelesaiShort})'),
                            ))
                        .toList(),
                    onChanged: (v) => setDlg(() => selectedShift = v!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedWilayah,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Wilayah Tugas'),
                    items: _wilayah
                        .map((w) => DropdownMenuItem(value: w.id, child: Text(w.namaWilayah)))
                        .toList(),
                    onChanged: (v) => setDlg(() => selectedWilayah = v!),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime.now().add(const Duration(days: 180)),
                      );
                      if (d != null) setDlg(() => selectedDate = d);
                    },
                    icon: const Icon(LucideIcons.calendar, size: 15),
                    label: Text('Tanggal: ${formatDateId(selectedDate.toIso8601String(), withDayName: true)}'),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      if (existing != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                          onPressed: saving
                              ? null
                              : () async {
                                  setDlg(() => saving = true);
                                  try {
                                    await ref.read(dioProvider).delete('/schedules/${existing.id}');
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    await _loadAll();
                                  } catch (e) {
                                    setDlg(() => saving = false);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(LucideIcons.trash2, size: 15),
                          label: const Text('Hapus'),
                        ),
                      const Spacer(),
                      OutlinedButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                setDlg(() => saving = true);
                                try {
                                  final payload = {
                                    'id_teknisi': selectedTek,
                                    'id_shift': selectedShift,
                                    'id_wilayah': selectedWilayah,
                                    'tanggal': DateFormat('yyyy-MM-dd').format(selectedDate),
                                  };
                                  if (existing == null) {
                                    await ref.read(dioProvider).post('/schedules', data: payload);
                                  } else {
                                    await ref.read(dioProvider).put('/schedules/${existing.id}', data: payload);
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: AppColors.success,
                                        content: Text('Jadwal kerja berhasil disimpan.'),
                                      ),
                                    );
                                  }
                                  await _loadAll();
                                } catch (e) {
                                  setDlg(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                                    );
                                  }
                                }
                              },
                        child: Text(saving ? 'Menyimpan...' : 'Simpan'),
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
  }

  /// Master Shift & Wilayah Dialog (preserves full KF-03 CRUD cleanly!)
  Future<void> _openMasterDataDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: WayconetDialogHeader(
                    title: 'Kelola Master Shift & Wilayah Tugas',
                    icon: LucideIcons.slidersHorizontal,
                    onClose: () => Navigator.pop(ctx),
                  ),
                ),
                const TabBar(
                  labelColor: AppColors.actionPrimary,
                  indicatorColor: AppColors.actionPrimary,
                  tabs: [
                    Tab(text: 'Master Shift'),
                    Tab(text: 'Wilayah & Radius GPS'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Shifts
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _openShiftForm();
                              },
                              icon: const Icon(LucideIcons.plus, size: 15),
                              label: const Text('Tambah Shift'),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ..._shifts.map(
                            (s) => ListTile(
                              title: Text(s.namaShift, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('${s.jamMulaiShort} – ${s.jamSelesaiShort}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(LucideIcons.pencil, size: 16),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _openShiftForm(s);
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(LucideIcons.trash2, color: AppColors.danger, size: 16),
                                    onPressed: () async {
                                      Navigator.pop(ctx);
                                      await _deleteMaster('/shifts/${s.id}');
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      // Wilayah
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _openWilayahForm();
                              },
                              icon: const Icon(LucideIcons.plus, size: 15),
                              label: const Text('Tambah Wilayah'),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ..._wilayah.map(
                            (w) => ListTile(
                              title: Text(w.namaWilayah, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('GPS: ${w.latitude}, ${w.longitude} · Radius: ${w.radiusMeter} m'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(LucideIcons.pencil, size: 16),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _openWilayahForm(w);
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(LucideIcons.trash2, color: AppColors.danger, size: 16),
                                    onPressed: () async {
                                      Navigator.pop(ctx);
                                      await _deleteMaster('/wilayah/${w.id}');
                                    },
                                  ),
                                ],
                              ),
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
        ),
      ),
    );
  }

  Future<void> _openShiftForm([ShiftModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.namaShift ?? '');
    final startCtrl = TextEditingController(text: existing?.jamMulaiShort ?? '07:00');
    final endCtrl = TextEditingController(text: existing?.jamSelesaiShort ?? '15:00');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Shift' : 'Edit Shift'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Shift')),
            const SizedBox(height: 10),
            TextField(controller: startCtrl, decoration: const InputDecoration(labelText: 'Jam Mulai (HH:mm)')),
            const SizedBox(height: 10),
            TextField(controller: endCtrl, decoration: const InputDecoration(labelText: 'Jam Selesai (HH:mm)')),
          ],
        ),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              try {
                final payload = {
                  'nama_shift': nameCtrl.text.trim(),
                  'jam_mulai': startCtrl.text.trim(),
                  'jam_selesai': endCtrl.text.trim(),
                };
                if (existing == null) {
                  await ref.read(dioProvider).post('/shifts', data: payload);
                } else {
                  await ref.read(dioProvider).put('/shifts/${existing.id}', data: payload);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                  );
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _openWilayahForm([WilayahModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.namaWilayah ?? '');
    final latCtrl = TextEditingController(text: existing?.latitude.toString() ?? '-7.3384');
    final lngCtrl = TextEditingController(text: existing?.longitude.toString() ?? '112.7956');
    final radCtrl = TextEditingController(text: (existing?.radiusMeter ?? 500).toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Wilayah' : 'Edit Wilayah'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Wilayah')),
            const SizedBox(height: 10),
            TextField(controller: latCtrl, decoration: const InputDecoration(labelText: 'Latitude')),
            const SizedBox(height: 10),
            TextField(controller: lngCtrl, decoration: const InputDecoration(labelText: 'Longitude')),
            const SizedBox(height: 10),
            TextField(controller: radCtrl, decoration: const InputDecoration(labelText: 'Radius (meter)')),
          ],
        ),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              try {
                final payload = {
                  'nama_wilayah': nameCtrl.text.trim(),
                  'latitude': double.tryParse(latCtrl.text.trim()) ?? 0,
                  'longitude': double.tryParse(lngCtrl.text.trim()) ?? 0,
                  'radius_meter': int.tryParse(radCtrl.text.trim()) ?? 500,
                };
                if (existing == null) {
                  await ref.read(dioProvider).post('/wilayah', data: payload);
                } else {
                  await ref.read(dioProvider).put('/wilayah/${existing.id}', data: payload);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                  );
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteMaster(String endpoint) async {
    try {
      await ref.read(dioProvider).delete(endpoint);
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    }
  }

  Color _shiftAccentColor(String? name) {
    final lower = (name ?? '').toLowerCase();
    if (lower.contains('siang')) return AppColors.warningDot;
    if (lower.contains('malam')) return AppColors.infoDot;
    return AppColors.actionPrimary;
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(adminSearchQueryProvider).trim().toLowerCase();
    final weekDays = List.generate(7, (i) => _weekStart.add(Duration(days: i)));
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    String weekLabel;
    try {
      final s = DateFormat('d', 'id_ID').format(weekDays.first);
      final e = DateFormat('d MMMM yyyy', 'id_ID').format(weekDays.last);
      weekLabel = '$s – $e';
    } catch (_) {
      weekLabel = '${DateFormat('dd').format(weekDays.first)} – ${DateFormat('dd MMM yyyy').format(weekDays.last)}';
    }

    final filteredTechs = _technicians.where((t) {
      if (_wilayahFilter != null && t.wilayahDefaultId != _wilayahFilter) return false;
      if (search.isNotEmpty) {
        return t.nama.toLowerCase().contains(search) ||
            (t.wilayahHariIni?.toLowerCase().contains(search) ?? false);
      }
      return true;
    }).toList();

    final visibleTechs = _showAllTechs ? filteredTechs : filteredTechs.take(8).toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Shift & Jadwal',
            subtitle: 'Atur shift mingguan teknisi. Satu teknisi hanya boleh punya satu shift per hari.',
            trailing: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _openMasterDataDialog,
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
                  label: const Text('Master Shift & Wilayah'),
                ),
                OutlinedButton.icon(
                  onPressed: _copying ? null : _copyPreviousWeek,
                  icon: const Icon(LucideIcons.copy, size: 15),
                  label: Text(_copying ? 'Menyalin...' : 'Salin dari minggu lalu'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openScheduleForm(),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: const Text('Tambah jadwal'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Toolbar Row (Week navigator + Wilayah filter + Legend + Minggu/Bulan switch)
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderDefault),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(LucideIcons.chevronLeft, size: 16),
                          onPressed: () {
                            setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7)));
                            _loadAll();
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            weekLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AppTextStyles.tabularFeatures,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(LucideIcons.chevronRight, size: 16),
                          onPressed: () {
                            setState(() => _weekStart = _weekStart.add(const Duration(days: 7)));
                            _loadAll();
                          },
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final now = DateTime.now();
                      setState(() {
                        _weekStart = DateTime(now.year, now.month, now.day)
                            .subtract(Duration(days: now.weekday - 1));
                      });
                      _loadAll();
                    },
                    child: const Text('Minggu ini'),
                  ),
                  SizedBox(
                    width: 170,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _wilayahFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(LucideIcons.mapPin, size: 15),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Semua wilayah', style: TextStyle(fontSize: 13))),
                        ..._wilayah.map(
                          (w) => DropdownMenuItem(value: w.id, child: Text(w.namaWilayah, style: const TextStyle(fontSize: 13))),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _wilayahFilter = v);
                        _loadAll();
                      },
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 14,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const _LegendChip(color: AppColors.actionPrimary, label: 'Pagi 07.00–15.00'),
                  const _LegendChip(color: AppColors.warningDot, label: 'Siang 13.00–21.00'),
                  const _LegendChip(color: AppColors.tealStatus, label: 'Izin'),
                  const _LegendChip(color: AppColors.infoDot, label: 'Sakit'),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderDefault),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SegmentBtn(
                          label: 'Minggu',
                          active: _viewMode == 'minggu',
                          onTap: () {
                            setState(() => _viewMode = 'minggu');
                            _loadAll();
                          },
                        ),
                        _SegmentBtn(
                          label: 'Bulan',
                          active: _viewMode == 'bulan',
                          onTap: () {
                            setState(() => _viewMode = 'bulan');
                            _loadAll();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Conflict Alert Banner (Figma Image 8)
          if (_conflicts.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.triangleAlert, color: AppColors.danger, size: 18),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_conflicts.length} jadwal bentrok perlu diperbaiki',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.danger,
                          ),
                        ),
                        Text(
                          '${_conflicts.first.namaTeknisi} terjadwal ${_conflicts.first.shifts} pada ${formatDateId(_conflicts.first.tanggal)}.',
                          style: const TextStyle(fontSize: 12, color: AppColors.danger),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    onPressed: () {
                      final firstConflictId = _conflicts.first.scheduleIds.firstOrNull;
                      final target = _schedules.where((s) => s.id == firstConflictId).firstOrNull;
                      if (target != null) _openScheduleForm(existing: target);
                    },
                    child: const Text('Perbaiki jadwal'),
                  ),
                ],
              ),
            ),
          ],

          if (_loading)
            const WayconetSkeletonList(itemCount: 5, itemHeight: 74)
          else if (_viewMode == 'bulan')
            _buildMonthListCard()
          else
            _buildWeeklyMatrixCard(weekDays, todayStr, visibleTechs, filteredTechs.length),
        ],
      ),
    );
  }

  Widget _buildWeeklyMatrixCard(
    List<DateTime> weekDays,
    String todayStr,
    List<TechnicianAvailableModel> visibleTechs,
    int totalTechs,
  ) {
    final dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final fmt = DateFormat('yyyy-MM-dd');

    return WayconetCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 980),
              child: Column(
                children: [
                  // Header row
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.bgSubtle,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                      border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 190,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Text(
                              'Teknisi',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textTertiary),
                            ),
                          ),
                        ),
                        ...List.generate(7, (idx) {
                          final d = weekDays[idx];
                          final dStr = fmt.format(d);
                          final isToday = dStr == todayStr;
                          String shortDate;
                          try {
                            shortDate = DateFormat('d MMM', 'id_ID').format(d);
                          } catch (_) {
                            shortDate = DateFormat('d MMM').format(d);
                          }
                          return Container(
                            width: 114,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            color: isToday ? AppColors.bgSelected : Colors.transparent,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dayNames[idx],
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isToday ? AppColors.actionPrimary : AppColors.textTertiary,
                                  ),
                                ),
                                Text(
                                  isToday ? '$shortDate · Hari ini' : shortDate,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                                    color: isToday ? AppColors.actionPrimary : AppColors.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // Rows per technician
                  ...visibleTechs.map((tech) {
                    return Container(
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 190,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              child: Row(
                                children: [
                                  InitialsAvatar(name: tech.nama, radius: 15),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tech.nama,
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          tech.wilayahHariIni ?? '-',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ...List.generate(7, (idx) {
                            final d = weekDays[idx];
                            final dStr = fmt.format(d);
                            final isToday = dStr == todayStr;

                            final dayScheds = _schedules
                                .where((s) => s.idTeknisi == tech.id && s.tanggal.startsWith(dStr))
                                .toList();

                            final activeLeave = _leaves.where((l) {
                              if (l.idTeknisi != tech.id) return false;
                              return dStr.compareTo(l.tglMulai) >= 0 && dStr.compareTo(l.tglSelesai) <= 0;
                            }).firstOrNull;

                            Widget cellChild;
                            if (dayScheds.length > 1) {
                              cellChild = InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _openScheduleForm(existing: dayScheds.first),
                                child: Container(
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.danger),
                                  ),
                                  child: const Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(LucideIcons.triangleAlert, size: 11, color: AppColors.danger),
                                          SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              'Jadwal ganda',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.danger),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'Klik perbaiki',
                                        style: TextStyle(fontSize: 10, color: AppColors.danger),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } else if (activeLeave != null) {
                              final isSakit = activeLeave.jenis == 'sakit';
                              cellChild = Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                alignment: Alignment.centerLeft,
                                decoration: BoxDecoration(
                                  color: isSakit ? AppColors.infoBg : AppColors.tealStatusBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: StatusBadge(label: activeLeave.jenis),
                              );
                            } else if (dayScheds.length == 1) {
                              final sched = dayScheds.first;
                              final accent = _shiftAccentColor(sched.shift?.namaShift);
                              cellChild = InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _openScheduleForm(existing: sched),
                                child: Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: AppColors.bgSurface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.borderDefault),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 3.5,
                                        decoration: BoxDecoration(
                                          color: accent,
                                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(8)),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              sched.shift?.shortLabel ?? 'Shift',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              sched.shift != null
                                                  ? '${sched.shift!.jamMulaiShort}–${sched.shift!.jamSelesaiShort}'
                                                  : '',
                                              style: const TextStyle(fontSize: 10.5, color: AppColors.textTertiary),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } else {
                              cellChild = InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _openScheduleForm(preselectTekId: tech.id, preselectDate: d),
                                child: Container(
                                  height: 48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.bgSubtle,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.borderSubtle),
                                  ),
                                  child: const Text(
                                    'Libur',
                                    style: TextStyle(fontSize: 11.5, color: AppColors.textDisabled),
                                  ),
                                ),
                              );
                            }

                            return Container(
                              width: 114,
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                              color: isToday ? AppColors.bgSelected.withValues(alpha: 0.45) : Colors.transparent,
                              child: cellChild,
                            );
                          }),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          // Footer
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Text(
                  'Menampilkan ${visibleTechs.length} dari $totalTechs teknisi · ${_schedules.length} shift terjadwal minggu ini',
                  style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                ),
                const Spacer(),
                if (totalTechs > 8)
                  TextButton(
                    onPressed: () => setState(() => _showAllTechs = !_showAllTechs),
                    child: Text(_showAllTechs ? 'Ringkas tampilan' : 'Lihat semua teknisi'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthListCard() {
    if (_schedules.isEmpty) {
      return const WayconetCard(
        child: EmptyStateView(message: 'Belum ada jadwal kerja pada bulan ini.'),
      );
    }
    return WayconetCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daftar Jadwal Bulan ${DateFormat('MMMM yyyy', 'id_ID').format(_weekStart)} (${_schedules.length} shift)',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
          ),
          const SizedBox(height: 12),
          ..._schedules.take(40).map(
                (j) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                  ),
                  child: Row(
                    children: [
                      InitialsAvatar(name: j.namaTeknisi, radius: 15),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(j.namaTeknisi, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Text(
                              '${formatDateId(j.tanggal, withDayName: true)} · ${j.shift?.namaShift ?? '-'} (${j.shift?.jamMulaiShort ?? ''}–${j.shift?.jamSelesaiShort ?? ''}) · ${j.wilayah?.namaWilayah ?? '-'}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.pencil, size: 16),
                        onPressed: () => _openScheduleForm(existing: j),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      ],
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _SegmentBtn({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.bgMuted : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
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
