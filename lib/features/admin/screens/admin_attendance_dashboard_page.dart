import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/utils/file_downloader.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/admin_providers.dart';

/// Matches Figma Images 5, 6, 7: Rekap Kehadiran (Tabel + Peta Real-Time + Modal Ubah Status + Modal Export).
class AdminAttendanceDashboardPage extends ConsumerStatefulWidget {
  const AdminAttendanceDashboardPage({super.key});

  @override
  ConsumerState<AdminAttendanceDashboardPage> createState() =>
      _AdminAttendanceDashboardPageState();
}

class _AdminAttendanceDashboardPageState
    extends ConsumerState<AdminAttendanceDashboardPage> {
  DateTime _selectedDate = DateTime.now();
  int? _wilayahId;
  int? _shiftId;
  String _statusTab = 'semua'; // semua, hadir, izin, sakit, alpha
  bool _isMapView = false;
  bool _loading = true;
  int _currentPage = 1;
  static const int _pageSize = 8;

  Timer? _pollingTimer;

  List<WilayahModel> _wilayahList = [];
  List<ShiftModel> _shiftList = [];
  List<AttendanceModel> _records = [];
  List<UnrecordedTechnicianRow> _unrecorded = [];
  List<TechnicianAvailableModel> _technicians = [];
  Map<String, int> _counts = {
    'semua': 0,
    'hadir': 0,
    'izin': 0,
    'sakit': 0,
    'alpha': 0,
  };
  int? _selectedRowId;

  @override
  void initState() {
    super.initState();
    _loadReferenceAndData();
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _loadData(silent: true);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadReferenceAndData() async {
    try {
      final dio = ref.read(dioProvider);
      final refs = await Future.wait([
        dio.get('/wilayah'),
        dio.get('/shifts'),
      ]);
      if (mounted) {
        setState(() {
          _wilayahList = (refs[0].data['data'] as List? ?? [])
              .map((e) => WilayahModel.fromJson(e as Map<String, dynamic>))
              .toList();
          _shiftList = (refs[1].data['data'] as List? ?? [])
              .map((e) => ShiftModel.fromJson(e as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (_) {}
    await _loadData();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final dio = ref.read(dioProvider);
      final params = <String, dynamic>{
        'tanggal': DateFormat('yyyy-MM-dd').format(_selectedDate),
      };
      if (_wilayahId != null) params['wilayah_id'] = _wilayahId;
      if (_shiftId != null) params['shift_id'] = _shiftId;

      final results = await Future.wait([
        dio.get('/attendance', queryParameters: params),
        dio.get('/technicians/available'),
      ]);

      final attJson = results[0].data as Map<String, dynamic>;
      final list = (attJson['data'] as List? ?? [])
          .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final unrec = (attJson['unrecorded'] as List? ?? [])
          .map((e) => UnrecordedTechnicianRow.fromJson(e as Map<String, dynamic>))
          .toList();
      final techList = (results[1].data['data'] as List? ?? [])
          .map((e) => TechnicianAvailableModel.fromJson(e as Map<String, dynamic>))
          .toList();

      if (mounted) {
        setState(() {
          _records = list;
          _unrecorded = unrec;
          _technicians = techList;
          _counts = {
            'semua': list.length + unrec.length,
            'hadir': list.where((r) => r.statusKehadiran == 'hadir').length,
            'izin': list.where((r) => r.statusKehadiran == 'izin').length,
            'sakit': list.where((r) => r.statusKehadiran == 'sakit').length,
            'alpha': list.where((r) => r.statusKehadiran == 'alpha').length,
          };
          _currentPage = 1;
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadData();
    }
  }

  /// Figma Image 6: Modal Ubah status kehadiran
  Future<void> _openEditStatusModal({
    AttendanceModel? existing,
    UnrecordedTechnicianRow? unrecorded,
  }) async {
    final nama = existing?.namaTeknisi ?? unrecorded?.namaTeknisi ?? '-';
    final kode = existing?.kodeTeknisi ?? unrecorded?.kodeTeknisi ?? '-';
    final shiftName = existing?.shiftTugas?.namaShift ?? unrecorded?.shift?.namaShift ?? 'Shift Pagi';
    final oldStatus = existing?.statusKehadiran ?? 'belum_mulai';
    String newStatus = oldStatus == 'belum_mulai' ? 'hadir' : oldStatus;
    final reasonCtrl = TextEditingController();
    final jamMasukCtrl = TextEditingController(
      text: existing?.jamMasuk != null ? formatTimeOnly(existing!.jamMasuk) : '07:00',
    );
    final jamKeluarCtrl = TextEditingController(
      text: existing?.jamKeluar != null ? formatTimeOnly(existing!.jamKeluar) : '',
    );
    bool saving = false;

    String dateDisplay;
    try {
      dateDisplay = DateFormat('EEEE, d MMM yyyy', 'id_ID').format(_selectedDate);
    } catch (_) {
      dateDisplay = DateFormat('dd MMM yyyy').format(_selectedDate);
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          Widget statusCard(String val, String title, String desc) {
            final selected = newStatus == val;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setDlg(() => newStatus = val),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: selected ? AppColors.bgSelected : AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? AppColors.actionPrimary : AppColors.borderDefault,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: AppMotion.fast,
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? AppColors.actionPrimary : Colors.transparent,
                        border: Border.all(
                          color: selected ? AppColors.actionPrimary : AppColors.borderStrong,
                          width: 1.5,
                        ),
                      ),
                      child: selected
                          ? const Icon(LucideIcons.check, size: 11, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            desc,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WayconetDialogHeader(
                      title: 'Ubah status kehadiran',
                      subtitle: '$nama · $kode · $dateDisplay · $shiftName',
                      icon: LucideIcons.pencil,
                      onClose: saving ? null : () => Navigator.pop(ctx),
                    ),
                    const SizedBox(height: 16),

                    // Transition Preview Pill Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.bgSubtle,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Status saat ini',
                            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                          ),
                          const Spacer(),
                          StatusBadge(label: oldStatus),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(LucideIcons.arrowRight, size: 14, color: AppColors.textTertiary),
                          ),
                          StatusBadge(label: newStatus),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Status baru',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    statusCard('hadir', 'Hadir', 'Wajib isi jam masuk dan keluar dari bukti yang sah.'),
                    statusCard('izin', 'Izin', 'Mengurangi kuota izin teknisi.'),
                    statusCard('sakit', 'Sakit', 'Lampirkan surat dokter bila lebih dari 1 hari.'),
                    statusCard('alpha', 'Alpha', 'Tidak hadir tanpa keterangan.'),

                    if (newStatus == 'hadir') ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: jamMasukCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jam Masuk (HH:mm)',
                                hintText: '07:00',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: jamKeluarCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jam Keluar (opsional)',
                                hintText: '15:00',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),

                    const Text(
                      'Alasan perubahan (wajib)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Teknisi mengirim surat dokter lewat WhatsApp karena pengajuan di aplikasi gagal terkirim.',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Audit Notice
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.infoBg.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Row(
                        children: [
                          Icon(LucideIcons.history, size: 15, color: AppColors.info),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Perubahan dicatat di riwayat audit dengan nama Anda dan waktu server.',
                              style: TextStyle(fontSize: 12, color: AppColors.info, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: saving ? null : () => Navigator.pop(ctx),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (reasonCtrl.text.trim().length < 3) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: AppColors.danger,
                                        content: Text('Alasan perubahan wajib diisi minimal 3 karakter.'),
                                      ),
                                    );
                                    return;
                                  }
                                  setDlg(() => saving = true);
                                  try {
                                    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
                                    final payload = <String, dynamic>{
                                      'status_kehadiran': newStatus,
                                      'alasan_koreksi': reasonCtrl.text.trim(),
                                    };
                                    if (newStatus == 'hadir') {
                                      if (jamMasukCtrl.text.trim().length >= 5) {
                                        payload['jam_masuk'] = '$dateStr ${jamMasukCtrl.text.trim().substring(0, 5)}:00';
                                      }
                                      if (jamKeluarCtrl.text.trim().length >= 5) {
                                        payload['jam_keluar'] = '$dateStr ${jamKeluarCtrl.text.trim().substring(0, 5)}:00';
                                      }
                                    }

                                    if (existing != null) {
                                      await ref.read(dioProvider).patch('/attendance/${existing.id}', data: payload);
                                    } else if (unrecorded != null) {
                                      payload['id_teknisi'] = unrecorded.idTeknisi;
                                      payload['tanggal'] = dateStr;
                                      await ref.read(dioProvider).post('/attendance/manual', data: payload);
                                    }

                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          backgroundColor: AppColors.success,
                                          content: Text('Status kehadiran berhasil diperbarui & dicatat di audit log.'),
                                        ),
                                      );
                                    }
                                    await _loadData();
                                    ref.read(adminSummaryProvider.notifier).refresh(silent: true);
                                  } catch (e) {
                                    setDlg(() => saving = false);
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
                          child: Text(saving ? 'Menyimpan...' : 'Simpan perubahan'),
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

  /// Figma Image 7: Modal Export rekap kehadiran
  Future<void> _openExportModal() async {
    DateTime startDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
    DateTime endDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
    String format = 'excel'; // excel | pdf
    int? exportWilayahId;
    bool includeSummary = true;
    bool includeGps = false;
    bool exporting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final days = endDate.difference(startDate).inDays + 1;
          final tekCount = _technicians.isNotEmpty ? _technicians.length : 10;
          final estRows = tekCount * (days > 0 ? days : 1);

          Widget formatCard(String val, String title, String sub, IconData icon, Color iconColor) {
            final sel = format == val;
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setDlg(() => format = val),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: sel ? AppColors.bgSelected : AppColors.bgSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: sel ? AppColors.actionPrimary : AppColors.borderDefault,
                      width: sel ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: iconColor, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              sub,
                              style: const TextStyle(fontSize: 11, color: AppColors.textTertiary, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                      AnimatedContainer(
                        duration: AppMotion.fast,
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: sel ? AppColors.actionPrimary : Colors.transparent,
                          border: Border.all(
                            color: sel ? AppColors.actionPrimary : AppColors.borderStrong,
                            width: 1.5,
                          ),
                        ),
                        child: sel
                            ? const Icon(LucideIcons.check, size: 10, color: Colors.white)
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WayconetDialogHeader(
                      title: 'Export rekap kehadiran',
                      subtitle:
                          'File dibuat dari data yang sudah diverifikasi. Absensi yang masih menunggu ditandai terpisah.',
                      icon: LucideIcons.download,
                      onClose: exporting ? null : () => Navigator.pop(ctx),
                    ),
                    const SizedBox(height: 18),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Dari tanggal', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  alignment: Alignment.centerLeft,
                                  minimumSize: const Size(double.infinity, 42),
                                ),
                                onPressed: () async {
                                  final d = await showDatePicker(
                                    context: ctx,
                                    initialDate: startDate,
                                    firstDate: DateTime(2024),
                                    lastDate: endDate,
                                  );
                                  if (d != null) setDlg(() => startDate = d);
                                },
                                icon: const Icon(LucideIcons.calendar, size: 14),
                                label: Text(formatDateId(startDate.toIso8601String())),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Sampai tanggal', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  alignment: Alignment.centerLeft,
                                  minimumSize: const Size(double.infinity, 42),
                                ),
                                onPressed: () async {
                                  final d = await showDatePicker(
                                    context: ctx,
                                    initialDate: endDate,
                                    firstDate: startDate,
                                    lastDate: DateTime.now().add(const Duration(days: 60)),
                                  );
                                  if (d != null) setDlg(() => endDate = d);
                                },
                                icon: const Icon(LucideIcons.calendar, size: 14),
                                label: Text(formatDateId(endDate.toIso8601String())),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    const Text('Format', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        formatCard(
                          'excel',
                          'Excel (.csv)',
                          'Satu sheet rapi, bisa difilter',
                          LucideIcons.layers,
                          AppColors.success,
                        ),
                        const SizedBox(width: 10),
                        formatCard(
                          'pdf',
                          'PDF',
                          'Siap cetak dan tanda tangan',
                          LucideIcons.fileText,
                          AppColors.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    const Text('Wilayah', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int?>(
                      initialValue: exportWilayahId,
                      isExpanded: true,
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text('Semua wilayah (${_wilayahList.length})'),
                        ),
                        ..._wilayahList.map(
                          (w) => DropdownMenuItem(value: w.id, child: Text(w.namaWilayah)),
                        ),
                      ],
                      onChanged: (v) => setDlg(() => exportWilayahId = v),
                    ),
                    const SizedBox(height: 12),

                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      title: const Text(
                        'Ringkasan per teknisi (hadir, izin, sakit, alpha, terlambat)',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: includeSummary,
                      onChanged: (v) => setDlg(() => includeSummary = v ?? true),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      title: const Text(
                        'Sertakan koordinat GPS dan tautan foto selfie',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: includeGps,
                      onChanged: (v) => setDlg(() => includeGps = v ?? false),
                    ),
                    const SizedBox(height: 6),

                    Row(
                      children: [
                        const Icon(LucideIcons.info, size: 14, color: AppColors.textTertiary),
                        const SizedBox(width: 6),
                        Text(
                          'Perkiraan $tekCount teknisi × $days hari · sekitar $estRows baris',
                          style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: exporting ? null : () => Navigator.pop(ctx),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: exporting
                              ? null
                              : () async {
                                  setDlg(() => exporting = true);
                                  try {
                                    final fmt = DateFormat('yyyy-MM-dd');
                                    final params = <String, dynamic>{
                                      'start_date': fmt.format(startDate),
                                      'end_date': fmt.format(endDate),
                                      'format': format,
                                      'include_summary': includeSummary ? 1 : 0,
                                      'include_gps': includeGps ? 1 : 0,
                                    };
                                    if (exportWilayahId != null) params['wilayah_id'] = exportWilayahId;

                                    final res = await ref.read(dioProvider).get<List<int>>(
                                      '/attendance/export',
                                      queryParameters: params,
                                      options: Options(responseType: ResponseType.bytes),
                                    );
                                    final ext = format == 'pdf' ? 'pdf' : 'csv';
                                    final mime = format == 'pdf'
                                        ? 'application/pdf'
                                        : 'text/csv; charset=utf-8';
                                    final msg = await downloadExportFile(
                                      bytes: Uint8List.fromList(res.data ?? <int>[]),
                                      filename: 'rekap-kehadiran-${fmt.format(startDate)}.$ext',
                                      mimeType: mime,
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(backgroundColor: AppColors.success, content: Text(msg)),
                                      );
                                    }
                                  } catch (e) {
                                    setDlg(() => exporting = false);
                                    if (mounted) {
                                      final msg = (e is DioException && e.response?.statusCode == 404)
                                          ? 'Data absensi periode ini kosong (404).'
                                          : extractApiError(e);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(backgroundColor: AppColors.danger, content: Text(msg)),
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(LucideIcons.download, size: 15),
                          label: Text(
                            exporting
                                ? 'Mengunduh...'
                                : (format == 'pdf' ? 'Unduh PDF' : 'Unduh Excel'),
                          ),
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

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(adminSearchQueryProvider).trim().toLowerCase();

    // Combine recorded + unrecorded rows for "Semua" tab
    final List<({AttendanceModel? rec, UnrecordedTechnicianRow? unrec})> allDisplayRows = [];
    for (final r in _records) {
      if (_statusTab != 'semua' && r.statusKehadiran != _statusTab) continue;
      if (search.isNotEmpty) {
        final match = r.namaTeknisi.toLowerCase().contains(search) ||
            r.kodeTeknisi.toLowerCase().contains(search) ||
            (r.wilayahTugas?.namaWilayah.toLowerCase().contains(search) ?? false);
        if (!match) continue;
      }
      allDisplayRows.add((rec: r, unrec: null));
    }
    if (_statusTab == 'semua') {
      for (final u in _unrecorded) {
        if (search.isNotEmpty) {
          final match = u.namaTeknisi.toLowerCase().contains(search) ||
              u.kodeTeknisi.toLowerCase().contains(search) ||
              (u.wilayah?.namaWilayah.toLowerCase().contains(search) ?? false);
          if (!match) continue;
        }
        allDisplayRows.add((rec: null, unrec: u));
      }
    }

    final totalRows = allDisplayRows.length;
    final totalPages = (totalRows / _pageSize).ceil().clamp(1, 999);
    final safePage = _currentPage.clamp(1, totalPages);
    final startIdx = (safePage - 1) * _pageSize;
    final endIdx = (startIdx + _pageSize).clamp(0, totalRows);
    final pageRows = allDisplayRows.sublist(startIdx, endIdx);

    String datePillLabel;
    try {
      datePillLabel = DateFormat('EEE, d MMM yyyy', 'id_ID').format(_selectedDate);
    } catch (_) {
      datePillLabel = DateFormat('dd MMM yyyy').format(_selectedDate);
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Rekap Kehadiran',
            subtitle: 'Kehadiran harian teknisi lapangan. Absensi baru masuk otomatis tanpa memuat ulang halaman.',
            trailing: OutlinedButton.icon(
              onPressed: _openExportModal,
              icon: const Icon(LucideIcons.download, size: 15),
              label: const Text('Ekspor rekap bulanan'),
            ),
          ),
          const SizedBox(height: 16),

          // Filter Toolbar + Tabel / Peta toggle
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(LucideIcons.calendar, size: 14),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(datePillLabel),
                        const SizedBox(width: 5),
                        const Icon(LucideIcons.chevronDown, size: 14),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 175,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _wilayahId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(LucideIcons.mapPin, size: 15),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Semua wilayah', style: TextStyle(fontSize: 13))),
                        ..._wilayahList.map(
                          (w) => DropdownMenuItem(value: w.id, child: Text(w.namaWilayah, style: const TextStyle(fontSize: 13))),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _wilayahId = v);
                        _loadData();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 155,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _shiftId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(LucideIcons.clock, size: 15),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Semua shift', style: TextStyle(fontSize: 13))),
                        ..._shiftList.map(
                          (s) => DropdownMenuItem(value: s.id, child: Text(s.namaShift, style: const TextStyle(fontSize: 13))),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _shiftId = v);
                        _loadData();
                      },
                    ),
                  ),
                ],
              ),
              // Tabel | Peta Segmented Switch (Figma Images 6 & 7)
              Container(
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderDefault),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ViewToggleBtn(
                      icon: LucideIcons.layers,
                      label: 'Tabel',
                      active: !_isMapView,
                      onTap: () => setState(() => _isMapView = false),
                    ),
                    _ViewToggleBtn(
                      icon: LucideIcons.map,
                      label: 'Peta',
                      active: _isMapView,
                      onTap: () => setState(() => _isMapView = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Status Underline Tabs
          FigmaUnderlineTabs(
            activeKey: _statusTab,
            onChanged: (k) => setState(() {
              _statusTab = k;
              _currentPage = 1;
            }),
            tabs: [
              UnderlineTabItem(key: 'semua', label: 'Semua', count: _counts['semua']),
              UnderlineTabItem(key: 'hadir', label: 'Hadir', count: _counts['hadir']),
              UnderlineTabItem(key: 'izin', label: 'Izin', count: _counts['izin']),
              UnderlineTabItem(key: 'sakit', label: 'Sakit', count: _counts['sakit']),
              UnderlineTabItem(key: 'alpha', label: 'Alpha', count: _counts['alpha']),
            ],
          ),
          const SizedBox(height: 16),

          if (_loading)
            const WayconetSkeletonList(itemCount: 5, itemHeight: 74)
          else if (_isMapView)
            _buildRealtimeMapCard()
          else
            _buildAttendanceTableCard(pageRows, startIdx, endIdx, totalRows, safePage, totalPages),
        ],
      ),
    );
  }

  Widget _buildRealtimeMapCard() {
    final markers = <Marker>[];
    for (final t in _technicians) {
      if (t.latitude != null && t.longitude != null) {
        markers.add(
          Marker(
            point: LatLng(t.latitude!, t.longitude!),
            width: 136,
            height: 54,
            child: GestureDetector(
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${t.nama} (${t.kodeTeknisi}) · ${t.isOnDutyToday ? "On-Duty" : "Off-Duty"} · GPS: ${t.latitude!.toStringAsFixed(4)}, ${t.longitude!.toStringAsFixed(4)}${t.akurasiGps != null ? " (±${t.akurasiGps!.toStringAsFixed(0)} m)" : ""}',
                    ),
                  ),
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: t.isOnDutyToday ? AppColors.actionPrimary : AppColors.textSecondary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      t.nama.split(' ').first,
                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      color: t.isOnDutyToday ? AppColors.successDot : AppColors.dangerDot,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: AppShadows.card,
                    ),
                    child: const Icon(
                      LucideIcons.mapPin,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }

    final circles = _wilayahList
        .map(
          (w) => CircleMarker(
            point: LatLng(w.latitude, w.longitude),
            radius: w.radiusMeter.toDouble(),
            useRadiusInMeter: true,
            color: AppColors.actionPrimary.withValues(alpha: 0.12),
            borderColor: AppColors.actionPrimary.withValues(alpha: 0.65),
            borderStrokeWidth: 1.5,
          ),
        )
        .toList();

    return WayconetCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.map, size: 18, color: AppColors.actionPrimary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Peta Sebaran Lokasi & Radius Wilayah Teknisi (Real-Time)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
              ),
              Text(
                '${markers.length} teknisi terlacak · ${_wilayahList.length} zona radius',
                style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 440,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: FlutterMap(
                options: const MapOptions(
                  initialCenter: LatLng(-7.3160, 112.7750),
                  initialZoom: 12.2,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'id.wayconet.app',
                  ),
                  CircleLayer(circles: circles),
                  MarkerLayer(markers: markers),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceTableCard(
    List<({AttendanceModel? rec, UnrecordedTechnicianRow? unrec})> pageRows,
    int startIdx,
    int endIdx,
    int totalRows,
    int safePage,
    int totalPages,
  ) {
    if (pageRows.isEmpty) {
      return const WayconetCard(
        child: EmptyStateView(message: 'Belum ada data kehadiran pada tanggal dan filter ini.'),
      );
    }

    return WayconetCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 940),
              child: Column(
                children: [
                  // Header Row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: const BoxDecoration(
                      color: AppColors.bgSubtle,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                      border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(width: 210, child: _Th('TEKNISI')),
                        SizedBox(width: 110, child: _Th('SHIFT')),
                        SizedBox(width: 135, child: _Th('WILAYAH')),
                        SizedBox(width: 130, child: _Th('MASUK')),
                        SizedBox(width: 90, child: _Th('KELUAR')),
                        SizedBox(width: 130, child: _Th('LOKASI & FOTO')),
                        SizedBox(width: 110, child: _Th('STATUS')),
                        SizedBox(width: 36),
                      ],
                    ),
                  ),

                  // Data Rows
                  ...pageRows.map((entry) {
                    final r = entry.rec;
                    final u = entry.unrec;
                    final rowKey = r != null ? r.id : -(u!.idTeknisi);
                    final isSelected = _selectedRowId == rowKey;
                    final nama = r?.namaTeknisi ?? u!.namaTeknisi;
                    final kode = r?.kodeTeknisi ?? u!.kodeTeknisi;
                    final shift = r?.shiftTugas ?? u?.shift;
                    final wilayah = r?.wilayahTugas ?? u?.wilayah;

                    Widget lokasiWidget;
                    if (r == null || r.jamMasuk == null) {
                      lokasiWidget = const Text('—', style: TextStyle(color: AppColors.textDisabled));
                    } else if (r.terindikasiFakeGps) {
                      lokasiWidget = const StatusBadge(label: 'Lokasi palsu', semanticKey: 'lokasi_palsu');
                    } else if (r.statusVerifikasi == 'valid') {
                      lokasiWidget = const StatusBadge(label: 'Terverifikasi', semanticKey: 'valid');
                    } else if (r.statusVerifikasi == 'ditolak') {
                      lokasiWidget = const StatusBadge(label: 'Ditolak', semanticKey: 'ditolak');
                    } else {
                      lokasiWidget = const StatusBadge(label: 'Menunggu', semanticKey: 'menunggu');
                    }

                    Widget statusWidget;
                    if (r == null) {
                      statusWidget = const StatusBadge(label: 'Belum mulai', semanticKey: 'belum_mulai');
                    } else if (r.terindikasiFakeGps && r.statusVerifikasi == 'menunggu') {
                      statusWidget = const StatusBadge(label: 'Ditinjau', semanticKey: 'ditinjau');
                    } else {
                      statusWidget = StatusBadge(label: r.statusKehadiran);
                    }

                    return InkWell(
                      onTap: () => setState(() => _selectedRowId = rowKey),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.bgSelected : Colors.transparent,
                          border: const Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                        ),
                        child: Row(
                          children: [
                            // Teknisi
                            SizedBox(
                              width: 210,
                              child: Row(
                                children: [
                                  InitialsAvatar(name: nama, radius: 16),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          nama,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          kode,
                                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Shift
                            SizedBox(
                              width: 110,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shift?.shortLabel ?? 'Pagi',
                                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                  ),
                                  Text(
                                    shift != null ? '${shift.jamMulaiShort}–${shift.jamSelesaiShort}' : '07.00–15.00',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                  ),
                                ],
                              ),
                            ),
                            // Wilayah
                            SizedBox(
                              width: 135,
                              child: Text(
                                wilayah?.namaWilayah ?? '-',
                                style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // Masuk
                            SizedBox(
                              width: 130,
                              child: r?.jamMasuk != null
                                  ? Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formatTimeOnly(r!.jamMasuk, withWib: true),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          r.terlambatMenit > 0
                                              ? 'Terlambat ${r.terlambatMenit} mnt'
                                              : 'Tepat waktu',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: r.terlambatMenit > 0 ? FontWeight.w600 : FontWeight.w400,
                                            color: r.terlambatMenit > 0 ? AppColors.warning : AppColors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    )
                                  : const Text('—', style: TextStyle(color: AppColors.textDisabled)),
                            ),
                            // Keluar
                            SizedBox(
                              width: 90,
                              child: Text(
                                r?.jamKeluar != null ? formatTimeOnly(r!.jamKeluar, withWib: true) : '—',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: r?.jamKeluar != null ? AppColors.textPrimary : AppColors.textDisabled,
                                ),
                              ),
                            ),
                            // Lokasi & foto
                            SizedBox(
                              width: 130,
                              child: Align(alignment: Alignment.centerLeft, child: lokasiWidget),
                            ),
                            // Status
                            SizedBox(
                              width: 110,
                              child: Align(alignment: Alignment.centerLeft, child: statusWidget),
                            ),
                            // Action menu
                            SizedBox(
                              width: 36,
                              child: PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                icon: const Icon(LucideIcons.moreHorizontal, size: 17, color: AppColors.textTertiary),
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _openEditStatusModal(existing: r, unrecorded: u);
                                  } else if (action == 'verify') {
                                    context.go('/admin/verification');
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(LucideIcons.pencil, size: 15),
                                        SizedBox(width: 8),
                                        Text('Ubah status kehadiran', style: TextStyle(fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                  if (r?.jamMasuk != null)
                                    const PopupMenuItem(
                                      value: 'verify',
                                      child: Row(
                                        children: [
                                          Icon(LucideIcons.shieldCheck, size: 15),
                                          SizedBox(width: 8),
                                          Text('Lihat verifikasi foto & GPS', style: TextStyle(fontSize: 13)),
                                        ],
                                      ),
                                    ),
                                ],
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

          // Pagination Footer
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Text(
                  'Menampilkan ${startIdx + 1}–$endIdx dari $totalRows teknisi',
                  style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                ),
                const Spacer(),
                _PageButton(
                  icon: LucideIcons.chevronLeft,
                  enabled: safePage > 1,
                  onTap: () => setState(() => _currentPage = safePage - 1),
                ),
                const SizedBox(width: 4),
                for (int p = 1; p <= totalPages; p++) ...[
                  _PageNumberButton(
                    page: p,
                    active: p == safePage,
                    onTap: () => setState(() => _currentPage = p),
                  ),
                  const SizedBox(width: 4),
                ],
                _PageButton(
                  icon: LucideIcons.chevronRight,
                  enabled: safePage < totalPages,
                  onTap: () => setState(() => _currentPage = safePage + 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Th extends StatelessWidget {
  final String text;
  const _Th(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTextStyles.tableHeader);
  }
}

class _ViewToggleBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ViewToggleBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.bgMuted : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppColors.textPrimary : AppColors.textTertiary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _PageButton({required this.icon, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: enabled ? onTap : null,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.borderDefault),
        ),
        child: Icon(icon, size: 16, color: enabled ? AppColors.textPrimary : AppColors.textDisabled),
      ),
    );
  }
}

class _PageNumberButton extends StatelessWidget {
  final int page;
  final bool active;
  final VoidCallback onTap;

  const _PageNumberButton({required this.page, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.bgSelected : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? AppColors.actionPrimary : AppColors.borderDefault),
        ),
        child: Text(
          '$page',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? AppColors.actionPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
