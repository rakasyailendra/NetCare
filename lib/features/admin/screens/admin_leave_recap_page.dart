import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/admin_providers.dart';

/// Matches Figma Images 9 & 10: Pengajuan Izin & Sakit + Recent Processed History + Modal Tolak.
class AdminLeaveRecapPage extends ConsumerStatefulWidget {
  const AdminLeaveRecapPage({super.key});

  @override
  ConsumerState<AdminLeaveRecapPage> createState() => _AdminLeaveRecapPageState();
}

class _AdminLeaveRecapPageState extends ConsumerState<AdminLeaveRecapPage> {
  String _tab = 'menunggu'; // menunggu | disetujui | ditolak
  String _selectedMonth = ''; // '' = semua bulan
  bool _loading = true;
  bool _processing = false;

  List<LeaveRequestModel> _leaves = [];
  List<LeaveRequestModel> _recentProcessed = [];
  Map<String, int> _counts = {'menunggu': 0, 'disetujui': 0, 'ditolak': 0};
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{'status': _tab};
      if (_selectedMonth.isNotEmpty) params['bulan'] = _selectedMonth;

      final res = await ref.read(dioProvider).get('/leave-requests', queryParameters: params);
      final body = res.data as Map<String, dynamic>;
      final countsMap = body['counts'] as Map<String, dynamic>? ?? {};
      final list = (body['data'] as List? ?? [])
          .map((e) => LeaveRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final recent = (body['diproses_terbaru'] as List? ?? [])
          .map((e) => LeaveRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _leaves = list;
        _recentProcessed = recent;
        _counts = {
          'menunggu': (countsMap['menunggu'] as num?)?.toInt() ?? 0,
          'disetujui': (countsMap['disetujui'] as num?)?.toInt() ?? 0,
          'ditolak': (countsMap['ditolak'] as num?)?.toInt() ?? 0,
        };
        if (list.isEmpty) {
          _selectedId = null;
        } else if (_selectedId == null || !list.any((e) => e.id == _selectedId)) {
          _selectedId = list.first.id;
        }
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
    }
  }

  String _formatDateRangeShort(String startStr, String endStr) {
    final s = DateTime.tryParse(startStr);
    final e = DateTime.tryParse(endStr);
    if (s == null || e == null) return startStr;
    try {
      if (s.year == e.year && s.month == e.month && s.day == e.day) {
        return DateFormat('d MMM', 'id_ID').format(s);
      }
      if (s.year == e.year && s.month == e.month) {
        return '${s.day}–${DateFormat('d MMM', 'id_ID').format(e)}';
      }
      return '${DateFormat('d MMM', 'id_ID').format(s)}–${DateFormat('d MMM', 'id_ID').format(e)}';
    } catch (_) {
      return '$startStr s/d $endStr';
    }
  }

  String _formatDateRangeLong(String startStr, String endStr) {
    final s = DateTime.tryParse(startStr);
    final e = DateTime.tryParse(endStr);
    if (s == null || e == null) return startStr;
    try {
      if (s.year == e.year && s.month == e.month && s.day == e.day) {
        return DateFormat('d MMM yyyy', 'id_ID').format(s);
      }
      if (s.year == e.year && s.month == e.month) {
        return '${s.day}–${DateFormat('d MMM yyyy', 'id_ID').format(e)}';
      }
      return '${DateFormat('d MMM', 'id_ID').format(s)}–${DateFormat('d MMM yyyy', 'id_ID').format(e)}';
    } catch (_) {
      return '$startStr – $endStr';
    }
  }

  Future<void> _approve(LeaveRequestModel leave) async {
    setState(() => _processing = true);
    try {
      await ref.read(dioProvider).patch('/leave-requests/${leave.id}', data: {
        'status': 'disetujui',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Pengajuan ${leave.jenis} ${leave.namaTeknisi} disetujui & Rekap Kehadiran diperbarui.'),
          ),
        );
      }
      await _loadData();
      ref.read(adminSummaryProvider.notifier).refresh(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  /// Matches Figma Image 10: Modal Tolak pengajuan izin
  Future<void> _openRejectModal(LeaveRequestModel leave) async {
    final reasonCtrl = TextEditingController();
    bool allowResubmit = true;
    bool busy = false;
    final rangeStr = _formatDateRangeShort(leave.tglMulai, leave.tglSelesai);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final len = reasonCtrl.text.trim().length;
          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WayconetDialogHeader(
                      title: 'Tolak pengajuan izin ${leave.namaTeknisi}?',
                      subtitle:
                          'Teknisi menerima notifikasi berikut alasannya. Kehadiran $rangeStr kembali mengikuti absensi; tanpa absen akan tercatat Alpha.',
                      icon: LucideIcons.circleX,
                      iconColor: AppColors.danger,
                      iconBg: AppColors.dangerBg,
                      onClose: busy ? null : () => Navigator.pop(ctx),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Alasan penolakan (wajib)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 3,
                      maxLength: 300,
                      onChanged: (_) => setDlg(() {}),
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: 'Contoh: Surat dokter belum mencantumkan tanggal pemeriksaan. Mohon unggah ulang surat yang lengkap.',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Minimal 15 karakter · $len/300',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: len >= 15 ? AppColors.textTertiary : AppColors.warning,
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      title: const Text(
                        'Izinkan teknisi mengajukan ulang untuk tanggal yang sama',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: allowResubmit,
                      onChanged: (v) => setDlg(() => allowResubmit = v ?? true),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: busy ? null : () => Navigator.pop(ctx),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                          onPressed: (busy || len < 15)
                              ? null
                              : () async {
                                  setDlg(() => busy = true);
                                  try {
                                    await ref.read(dioProvider).patch(
                                      '/leave-requests/${leave.id}',
                                      data: {
                                        'status': 'ditolak',
                                        'alasan_penolakan': reasonCtrl.text.trim(),
                                        'izinkan_ajukan_ulang': allowResubmit,
                                      },
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          backgroundColor: AppColors.warning,
                                          content: Text('Pengajuan izin ditolak & notifikasi dikirim ke teknisi.'),
                                        ),
                                      );
                                    }
                                    await _loadData();
                                    ref.read(adminSummaryProvider.notifier).refresh(silent: true);
                                  } catch (e) {
                                    setDlg(() => busy = false);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(LucideIcons.x, size: 15),
                          label: Text(busy ? 'Memproses...' : 'Tolak pengajuan'),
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

  Future<void> _openAttachment(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(adminSearchQueryProvider).trim().toLowerCase();
    final now = DateTime.now();
    final monthOptions = [
      '',
      ...List.generate(
        6,
        (i) => DateFormat('yyyy-MM').format(DateTime(now.year, now.month - i, 1)),
      ),
    ];

    final filtered = _leaves.where((l) {
      if (search.isEmpty) return true;
      return l.namaTeknisi.toLowerCase().contains(search) ||
          l.kodeTeknisi.toLowerCase().contains(search) ||
          l.alasan.toLowerCase().contains(search);
    }).toList();

    final selected = filtered.where((l) => l.id == _selectedId).firstOrNull ??
        (filtered.isNotEmpty ? filtered.first : null);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Pengajuan Izin & Sakit',
            subtitle: 'Pengajuan yang disetujui otomatis tercatat di Rekap Kehadiran sesuai jenisnya.',
            trailing: SizedBox(
              width: 195,
              child: DropdownButtonFormField<String>(
                initialValue: _selectedMonth,
                isExpanded: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(LucideIcons.calendar, size: 15),
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                ),
                items: monthOptions.map((m) {
                  String label = 'Semua bulan';
                  if (m.isNotEmpty) {
                    final dt = DateTime.tryParse('$m-01');
                    if (dt != null) {
                      try {
                        label = DateFormat('MMMM yyyy', 'id_ID').format(dt);
                      } catch (_) {
                        label = m;
                      }
                    }
                  }
                  return DropdownMenuItem(value: m, child: Text(label, style: const TextStyle(fontSize: 13)));
                }).toList(),
                onChanged: (v) {
                  setState(() => _selectedMonth = v ?? '');
                  _loadData();
                },
              ),
            ),
          ),
          const SizedBox(height: 16),

          FigmaUnderlineTabs(
            activeKey: _tab,
            onChanged: (k) {
              setState(() => _tab = k);
              _loadData();
            },
            tabs: [
              UnderlineTabItem(key: 'menunggu', label: 'Menunggu', count: _counts['menunggu']),
              UnderlineTabItem(key: 'disetujui', label: 'Disetujui', count: _counts['disetujui']),
              UnderlineTabItem(key: 'ditolak', label: 'Ditolak', count: _counts['ditolak']),
            ],
          ),
          const SizedBox(height: 18),

          if (_loading)
            const WayconetSkeletonList(itemCount: 4, itemHeight: 84)
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 880;
                final leftCol = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildRequestsTableCard(filtered, selected),
                    const SizedBox(height: 16),
                    _buildRecentProcessedCard(),
                  ],
                );
                final rightCol = selected != null
                    ? _buildDetailPanel(selected)
                    : const WayconetCard(
                        child: EmptyStateView(message: 'Pilih salah satu pengajuan untuk melihat detail.'),
                      );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 60, child: leftCol),
                      const SizedBox(width: 18),
                      Expanded(flex: 40, child: rightCol),
                    ],
                  );
                }
                return Column(
                  children: [
                    leftCol,
                    const SizedBox(height: 16),
                    rightCol,
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildRequestsTableCard(List<LeaveRequestModel> list, LeaveRequestModel? selected) {
    if (list.isEmpty) {
      return const WayconetCard(
        child: EmptyStateView(message: 'Tidak ada pengajuan pada tab ini.'),
      );
    }
    return WayconetCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 580),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: const BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                  border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
                ),
                child: const Row(
                  children: [
                    SizedBox(width: 195, child: _HeadLabel('TEKNISI')),
                    SizedBox(width: 86, child: _HeadLabel('JENIS')),
                    SizedBox(width: 100, child: _HeadLabel('TANGGAL')),
                    SizedBox(width: 72, child: _HeadLabel('DURASI')),
                    SizedBox(width: 110, child: _HeadLabel('DIAJUKAN')),
                  ],
                ),
              ),
              ...list.map((l) {
                final isSel = l.id == selected?.id;
                return Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                  ),
                  child: WayconetHoverTile(
                    showBorder: false,
                    radius: 0,
                    selected: isSel,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    onTap: () => setState(() => _selectedId = l.id),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 195,
                          child: Row(
                            children: [
                              InitialsAvatar(name: l.namaTeknisi, radius: 15),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l.namaTeknisi,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      l.kodeTeknisi,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textTertiary,
                                        fontFeatures: AppTextStyles.tabularFeatures,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 86,
                          child: Align(alignment: Alignment.centerLeft, child: StatusBadge(label: l.jenis)),
                        ),
                        SizedBox(
                          width: 100,
                          child: Text(
                            _formatDateRangeShort(l.tglMulai, l.tglSelesai),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              fontFeatures: AppTextStyles.tabularFeatures,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 72,
                          child: Text(
                            '${l.durasiHari} hari',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontFeatures: AppTextStyles.tabularFeatures,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            formatDateTime(l.createdAt),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textTertiary,
                              fontFeatures: AppTextStyles.tabularFeatures,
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
    );
  }

  Widget _buildRecentProcessedCard() {
    return WayconetCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Diproses 7 hari terakhir',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _tab = 'disetujui');
                    _loadData();
                  },
                  child: const Text('Lihat riwayat'),
                ),
              ],
            ),
          ),
          if (_recentProcessed.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Belum ada riwayat keputusan.', style: TextStyle(color: AppColors.textTertiary, fontSize: 13)),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 580),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: const BoxDecoration(
                        color: AppColors.bgSubtle,
                        border: Border.symmetric(horizontal: BorderSide(color: AppColors.borderSubtle)),
                      ),
                      child: const Row(
                        children: [
                          SizedBox(width: 195, child: _HeadLabel('TEKNISI')),
                          SizedBox(width: 82, child: _HeadLabel('JENIS')),
                          SizedBox(width: 96, child: _HeadLabel('TANGGAL')),
                          SizedBox(width: 106, child: _HeadLabel('KEPUTUSAN')),
                          SizedBox(width: 95, child: _HeadLabel('OLEH')),
                        ],
                      ),
                    ),
                    ..._recentProcessed.map(
                      (r) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 195,
                              child: Row(
                                children: [
                                  InitialsAvatar(name: r.namaTeknisi, radius: 14),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      r.namaTeknisi,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 82,
                              child: Align(alignment: Alignment.centerLeft, child: StatusBadge(label: r.jenis)),
                            ),
                            SizedBox(
                              width: 96,
                              child: Text(
                                _formatDateRangeShort(r.tglMulai, r.tglSelesai),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            SizedBox(
                              width: 106,
                              child: Align(alignment: Alignment.centerLeft, child: StatusBadge(label: r.status)),
                            ),
                            SizedBox(
                              width: 95,
                              child: Text(
                                r.namaPemroses ?? '-',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildDetailPanel(LeaveRequestModel l) {
    final sizeKb = l.lampiranUkuran != null ? '${(l.lampiranUkuran! / 1024).round()} KB' : 'Lampiran';
    return WayconetCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(name: l.namaTeknisi, radius: 19),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.namaTeknisi, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    Text(
                      '${l.kodeTeknisi} · ${l.shiftNama} · ${l.wilayahNama}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ),
              StatusBadge(label: l.jenis),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 14),

          // 2x2 Info Grid
          Row(
            children: [
              Expanded(
                child: _LeaveInfoCell(
                  label: 'Tanggal',
                  value: _formatDateRangeLong(l.tglMulai, l.tglSelesai),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LeaveInfoCell(
                  label: 'Durasi',
                  value: '${l.durasiHari} hari kerja',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _LeaveInfoCell(
                  label: 'Diajukan',
                  value: formatDateTime(l.createdAt),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LeaveInfoCell(
                  label: 'Sisa kuota izin',
                  value: '${l.sisaKuotaIzin} dari ${l.kuotaTotal} hari',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          const Text('Alasan', style: TextStyle(fontSize: 12, color: AppColors.textTertiary)),
          const SizedBox(height: 5),
          Text(
            l.alasan,
            style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary, height: 1.45),
          ),
          const SizedBox(height: 16),

          if (l.lampiranUrl != null && l.lampiranUrl!.isNotEmpty) ...[
            const Text('Lampiran', style: TextStyle(fontSize: 12, color: AppColors.textTertiary)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.bgSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderDefault),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.fileText, color: AppColors.danger, size: 17),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.lampiranNama ?? 'lampiran-izin',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '$sizeKb · diunggah dari aplikasi',
                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Lihat lampiran',
                    icon: const Icon(LucideIcons.eye, size: 16, color: AppColors.textSecondary),
                    onPressed: () => _openAttachment(l.lampiranUrl!),
                  ),
                  IconButton(
                    tooltip: 'Unduh lampiran',
                    icon: const Icon(LucideIcons.download, size: 16, color: AppColors.textSecondary),
                    onPressed: () => _openAttachment(l.lampiranUrl!),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Dampak ke jadwal Callout (Figma Image 9)
          if (l.dampakJadwal.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(LucideIcons.calendarClock, size: 15, color: AppColors.warning),
                      SizedBox(width: 6),
                      Text(
                        'Dampak ke jadwal',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.warning),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.dampakJadwal,
                    style: const TextStyle(fontSize: 12, color: AppColors.warning, height: 1.4),
                  ),
                ],
              ),
            ),

          if (l.alasanPenolakan != null && l.alasanPenolakan!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                'Alasan Penolakan: ${l.alasanPenolakan}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.danger),
              ),
            ),
          ],

          if (l.status == 'menunggu') ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.danger.withValues(alpha: 0.45)),
                  ),
                  onPressed: _processing ? null : () => _openRejectModal(l),
                  icon: const Icon(LucideIcons.x, size: 15),
                  label: const Text('Tolak'),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _processing ? null : () => _approve(l),
                  icon: const Icon(LucideIcons.check, size: 15),
                  label: Text(_processing ? 'Memproses...' : 'Setujui izin'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeadLabel extends StatelessWidget {
  final String text;
  const _HeadLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTextStyles.tableHeader);
  }
}

class _LeaveInfoCell extends StatelessWidget {
  final String label;
  final String value;
  const _LeaveInfoCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            fontFeatures: AppTextStyles.tabularFeatures,
          ),
        ),
      ],
    );
  }
}
