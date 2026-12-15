import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class TeknisiLeaveTab extends ConsumerStatefulWidget {
  const TeknisiLeaveTab({super.key});

  @override
  ConsumerState<TeknisiLeaveTab> createState() => _TeknisiLeaveTabState();
}

class _TeknisiLeaveTabState extends ConsumerState<TeknisiLeaveTab> {
  final _formKey = GlobalKey<FormState>();
  final _scrollCtrl = ScrollController();
  final _alasanCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String _jenis = 'izin';
  String _historyFilter = '';
  DateTime _tglMulai = DateTime.now();
  DateTime _tglSelesai = DateTime.now();
  Uint8List? _lampiranBytes;
  String? _lampiranName;

  bool _loading = true;
  bool _submitting = false;
  List<LeaveRequestModel> _requests = [];
  Timer? _polling;

  @override
  void initState() {
    super.initState();
    _loadLeaves();
    _polling = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted) _loadLeaves(silent: true);
    });
  }

  @override
  void dispose() {
    _polling?.cancel();
    _scrollCtrl.dispose();
    _alasanCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLeaves({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await ref.read(dioProvider).get('/leave-requests');
      final list = (res.data['data'] as List? ?? [])
          .map((e) => LeaveRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted) {
        setState(() {
          _requests = list;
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

  Future<void> _pickDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      initialDateRange: DateTimeRange(start: _tglMulai, end: _tglSelesai),
    );
    if (range != null) {
      setState(() {
        _tglMulai = range.start;
        _tglSelesai = range.end;
      });
    }
  }

  void _applyDatePreset(int offsetStartDays, int totalDays) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).add(Duration(days: offsetStartDays));
    final end = start.add(Duration(days: totalDays - 1));
    setState(() {
      _tglMulai = start;
      _tglSelesai = end;
    });
  }

  Future<void> _pickLampiran(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, maxWidth: 1400, imageQuality: 84);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _lampiranBytes = bytes;
        _lampiranName = picked.name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text('Gagal mengambil lampiran: $e')),
        );
      }
    }
  }

  void _useDemoLampiran() {
    const b64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    setState(() {
      _lampiranBytes = base64Decode(b64);
      _lampiranName = _jenis == 'sakit' ? 'surat_dokter_demo.png' : 'lampiran_izin_demo.png';
    });
  }

  void _prefillResubmit(LeaveRequestModel req) {
    final start = DateTime.tryParse(req.tglMulai) ?? DateTime.now();
    final end = DateTime.tryParse(req.tglSelesai) ?? start;
    setState(() {
      _jenis = req.jenis == 'sakit' ? 'sakit' : 'izin';
      _tglMulai = start;
      _tglSelesai = end.isBefore(start) ? start : end;
      _alasanCtrl.text = req.alasan;
    });
    _scrollCtrl.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Formulir telah diisi ulang dari pengajuan sebelumnya. Lengkapi lampiran lalu kirim.'),
      ),
    );
  }

  void _previewAttachmentUrl(String url, String? fileName) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WayconetDialogHeader(
                  title: fileName ?? 'Lampiran Pengajuan',
                  icon: LucideIcons.paperclip,
                  onClose: () => Navigator.pop(ctx),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 240,
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Container(
                        color: AppColors.bgMuted,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(16),
                        child: const Text(
                          'Lampiran tersimpan di server (file dokumen/PDF).',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final fmt = DateFormat('yyyy-MM-dd');
      final data = <String, dynamic>{
        'jenis': _jenis,
        'tgl_mulai': fmt.format(_tglMulai),
        'tgl_selesai': fmt.format(_tglSelesai),
        'alasan': _alasanCtrl.text.trim(),
      };
      if (_lampiranBytes != null) {
        data['lampiran'] = MultipartFile.fromBytes(
          _lampiranBytes!,
          filename: _lampiranName ?? 'lampiran.jpg',
        );
      }
      await ref.read(dioProvider).post('/leave-requests', data: FormData.fromMap(data));
      _alasanCtrl.clear();
      setState(() {
        _lampiranBytes = null;
        _lampiranName = null;
      });
      ref.read(teknisiDataVersionProvider.notifier).state++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Pengajuan izin/sakit berhasil dikirim ke Admin Operasional.'),
          ),
        );
      }
      await _loadLeaves(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(teknisiDataVersionProvider, (prev, next) {
      if (prev != null && prev != next && mounted) {
        _loadLeaves(silent: true);
      }
    });

    final kuota = ref.watch(authProvider).user?.teknisi?.kuotaIzinTahunan ?? 12;
    final usedDays = _requests
        .where((r) => r.status == 'disetujui')
        .fold<int>(0, (sum, r) => sum + r.durasiHari);
    final remaining = (kuota - usedDays).clamp(0, kuota);
    final duration = _tglSelesai.difference(_tglMulai).inDays + 1;

    final pendingCount = _requests.where((r) => r.status == 'menunggu').length;
    final approvedCount = _requests.where((r) => r.status == 'disetujui').length;
    final rejectedCount = _requests.where((r) => r.status == 'ditolak').length;

    final filtered = _historyFilter.isEmpty
        ? _requests
        : _requests.where((r) => r.status == _historyFilter).toList();

    return RefreshIndicator(
      onRefresh: _loadLeaves,
      child: ListView(
        controller: _scrollCtrl,
        padding: const EdgeInsets.all(16),
        children: [
          // 1. QUOTA & STATUS MONITORING CARD
          WayconetCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.actionPrimarySubtle,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.calendarCheck, color: AppColors.actionPrimary, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kuota Izin Tahunan',
                            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '$remaining dari $kuota hari tersisa',
                            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: 'Terpakai $usedDays hr',
                      semanticKey: remaining <= 2 ? 'terlambat' : 'izin',
                      showDot: false,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: kuota > 0 ? (remaining / kuota).clamp(0.0, 1.0) : 0,
                    minHeight: 7,
                    backgroundColor: AppColors.bgMuted,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      remaining <= 2 ? AppColors.warningDot : AppColors.actionPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _LeaveCountTile(
                        label: 'Menunggu',
                        count: pendingCount,
                        color: AppColors.warning,
                        bg: AppColors.warningBg,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _LeaveCountTile(
                        label: 'Disetujui',
                        count: approvedCount,
                        color: AppColors.success,
                        bg: AppColors.successBg,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _LeaveCountTile(
                        label: 'Ditolak',
                        count: rejectedCount,
                        color: AppColors.danger,
                        bg: AppColors.dangerBg,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. ENHANCED SUBMISSION FORM
          WayconetCard(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Buat Pengajuan Izin / Sakit',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Pengajuan yang disetujui Admin otomatis tercatat pada Rekap Kehadiran Anda.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'izin', label: Text('Izin'), icon: Icon(LucideIcons.calendarClock, size: 15)),
                      ButtonSegment(value: 'sakit', label: Text('Sakit'), icon: Icon(LucideIcons.activity, size: 15)),
                    ],
                    selected: {_jenis},
                    onSelectionChanged: (set) => setState(() => _jenis = set.first),
                  ),
                  const SizedBox(height: 12),

                  // Quick Date Presets
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Hari ini (1 hr)', style: TextStyle(fontSize: 11.5)),
                        onPressed: () => _applyDatePreset(0, 1),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Besok (1 hr)', style: TextStyle(fontSize: 11.5)),
                        onPressed: () => _applyDatePreset(1, 1),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Mulai besok (2 hr)', style: TextStyle(fontSize: 11.5)),
                        onPressed: () => _applyDatePreset(1, 2),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    onPressed: _pickDateRange,
                    icon: const Icon(LucideIcons.calendarDays, size: 16, color: AppColors.actionPrimary),
                    label: Text(
                      '${formatDateId(_tglMulai.toIso8601String())} — ${formatDateId(_tglSelesai.toIso8601String())} ($duration hari)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),

                  if (_jenis == 'sakit' && duration > 1) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.infoBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Row(
                        children: [
                          Icon(LucideIcons.info, size: 15, color: AppColors.info),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Sakit lebih dari 1 hari sangat disarankan melampirkan foto surat keterangan dokter.',
                              style: TextStyle(fontSize: 11.5, color: AppColors.info, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (_jenis == 'izin' && duration > remaining) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.triangleAlert, size: 15, color: AppColors.warning),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Durasi $duration hari melebihi sisa kuota izin Anda ($remaining hari).',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _alasanCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: _jenis == 'sakit' ? 'Keterangan Kondisi Sakit' : 'Alasan Pengajuan Izin',
                      hintText: _jenis == 'sakit'
                          ? 'Contoh: Demam tinggi, sudah periksa ke klinik dan disarankan istirahat.'
                          : 'Jelaskan keperluan izin Anda dengan singkat dan jelas...',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().length < 5) ? 'Alasan minimal 5 karakter' : null,
                  ),
                  const SizedBox(height: 12),

                  // Lampiran Upload with Camera / Gallery / Demo & Thumbnail Preview
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _jenis == 'sakit'
                              ? 'Lampiran Surat Dokter (Disarankan)'
                              : 'Lampiran Pendukung (Opsional)',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_lampiranBytes != null)
                        TextButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => setState(() {
                                    _lampiranBytes = null;
                                    _lampiranName = null;
                                  }),
                          icon: const Icon(LucideIcons.x, size: 14, color: AppColors.danger),
                          label: const Text('Hapus', style: TextStyle(fontSize: 12, color: AppColors.danger)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppColors.bgMuted,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _lampiranBytes != null ? AppColors.actionPrimary : AppColors.borderDefault,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _lampiranBytes != null
                            ? Image.memory(_lampiranBytes!, fit: BoxFit.cover)
                            : const Icon(LucideIcons.fileText, color: AppColors.textTertiary, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _submitting ? null : () => _pickLampiran(ImageSource.camera),
                                  icon: const Icon(LucideIcons.camera, size: 14),
                                  label: const Text('Kamera', style: TextStyle(fontSize: 12)),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _submitting ? null : () => _pickLampiran(ImageSource.gallery),
                                  icon: const Icon(LucideIcons.image, size: 14),
                                  label: const Text('Galeri', style: TextStyle(fontSize: 12)),
                                ),
                                TextButton.icon(
                                  onPressed: _submitting ? null : _useDemoLampiran,
                                  icon: const Icon(LucideIcons.sparkles, size: 14),
                                  label: const Text('Demo', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                            if (_lampiranName != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _lampiranName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textLink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              height: 17,
                              width: 17,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(LucideIcons.send, size: 15),
                      label: Text(_submitting ? 'Mengirim Pengajuan...' : 'Kirim Pengajuan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 3. FILTERABLE RIWAYAT PENGAJUAN
          const Text(
            'Riwayat Pengajuan Anda',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          FigmaUnderlineTabs(
            activeKey: _historyFilter,
            onChanged: (k) => setState(() => _historyFilter = k),
            tabs: [
              UnderlineTabItem(key: '', label: 'Semua', count: _requests.length),
              UnderlineTabItem(key: 'menunggu', label: 'Menunggu', count: pendingCount),
              UnderlineTabItem(key: 'disetujui', label: 'Disetujui', count: approvedCount),
              UnderlineTabItem(key: 'ditolak', label: 'Ditolak', count: rejectedCount),
            ],
          ),
          const SizedBox(height: 12),

          if (_loading)
            const WayconetSkeletonList(itemCount: 3, itemHeight: 84)
          else if (filtered.isEmpty)
            WayconetCard(
              child: EmptyStateView(
                icon: LucideIcons.fileText,
                message: _requests.isEmpty
                    ? 'Belum ada riwayat pengajuan izin atau sakit.'
                    : 'Tidak ada pengajuan dengan status ini.',
              ),
            )
          else
            ...filtered.map(
              (req) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WayconetCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(label: req.jenis),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${formatDateId(req.tglMulai)} – ${formatDateId(req.tglSelesai)} (${req.durasiHari} hr)',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ),
                          StatusBadge(label: req.status),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(req.alasan, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.35)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(LucideIcons.clock, size: 13, color: AppColors.textTertiary),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'Diajukan ${formatDateTime(req.createdAt)}${req.namaPemroses != null ? " · Oleh ${req.namaPemroses}" : ""}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (req.lampiranUrl != null && req.lampiranUrl!.isNotEmpty)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              onPressed: () => _previewAttachmentUrl(req.lampiranUrl!, req.lampiranNama),
                              icon: const Icon(LucideIcons.paperclip, size: 14),
                              label: const Text('Lampiran', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                      if (req.alasanPenolakan != null && req.alasanPenolakan!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Alasan Penolakan: ${req.alasanPenolakan}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (req.izinkanAjukanUlang) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.danger,
                                    side: const BorderSide(color: AppColors.danger),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  ),
                                  onPressed: () => _prefillResubmit(req),
                                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                                  label: const Text('Ajukan Ulang Tanggal Ini', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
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

class _LeaveCountTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final Color bg;

  const _LeaveCountTile({
    required this.label,
    required this.count,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
      child: Row(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: color,
              fontFeatures: AppTextStyles.tabularFeatures,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
