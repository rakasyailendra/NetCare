import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/admin_providers.dart';

/// Matches Figma Image 3: Verifikasi Lokasi & Foto (Master-Detail Queue + Photo Masuk/Keluar + GPS Metadata + Map Radius).
class AdminVerificationPage extends ConsumerStatefulWidget {
  const AdminVerificationPage({super.key});

  @override
  ConsumerState<AdminVerificationPage> createState() => _AdminVerificationPageState();
}

class _AdminVerificationPageState extends ConsumerState<AdminVerificationPage> {
  String _tab = 'menunggu'; // menunggu | selesai
  String _mediaMode = 'masuk'; // masuk | keluar | peta
  bool _loading = true;
  bool _submitting = false;

  List<AttendanceModel> _allRecords = [];
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(dioProvider).get('/attendance');
      final list = (res.data['data'] as List? ?? [])
          .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
          .where((a) => a.jamMasuk != null)
          .toList();

      setState(() {
        _allRecords = list;
        _loading = false;
        _ensureSelection();
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
    }
  }

  List<AttendanceModel> _filteredList(String search) {
    return _allRecords.where((a) {
      final tabMatch = _tab == 'menunggu'
          ? a.statusVerifikasi == 'menunggu'
          : a.statusVerifikasi != 'menunggu';
      if (!tabMatch) return false;
      if (search.isNotEmpty) {
        final q = search.toLowerCase();
        return a.namaTeknisi.toLowerCase().contains(q) ||
            a.kodeTeknisi.toLowerCase().contains(q) ||
            (a.wilayahTugas?.namaWilayah.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  void _ensureSelection() {
    final visible = _filteredList('');
    if (visible.isEmpty) {
      _selectedId = null;
    } else if (_selectedId == null || !visible.any((e) => e.id == _selectedId)) {
      _selectedId = visible.first.id;
      _mediaMode = 'masuk';
    }
  }

  Future<void> _approve(AttendanceModel item) async {
    setState(() => _submitting = true);
    try {
      await ref.read(dioProvider).patch('/attendance/${item.id}/verify', data: {
        'status_verifikasi': 'valid',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Lokasi & foto ${item.namaTeknisi} berhasil disetujui.'),
          ),
        );
      }
      await _load();
      ref.read(adminSummaryProvider.notifier).refresh(silent: true);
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

  Future<void> _openRejectModal(AttendanceModel item) async {
    final reasonCtrl = TextEditingController(
      text: item.terindikasiFakeGps
          ? 'Terdeteksi indikasi fake GPS / mock location pada absensi.'
          : (item.dalamRadius == false
              ? 'Titik koordinat berada di luar batas radius ${item.batasRadiusMeter} m wilayah tugas.'
              : ''),
    );
    bool busy = false;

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
                    title: 'Tolak absensi ${item.namaTeknisi}?',
                    subtitle:
                        'Status duty teknisi akan diubah menjadi off-duty dan notifikasi alasan penolakan dikirim ke aplikasi mobile.',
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
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Foto selfie tidak jelas atau titik GPS di luar wilayah tugas.',
                    ),
                  ),
                  const SizedBox(height: 20),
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
                        onPressed: busy
                            ? null
                            : () async {
                                if (reasonCtrl.text.trim().length < 5) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppColors.danger,
                                      content: Text('Alasan penolakan minimal 5 karakter.'),
                                    ),
                                  );
                                  return;
                                }
                                setDlg(() => busy = true);
                                try {
                                  await ref.read(dioProvider).patch(
                                    '/attendance/${item.id}/verify',
                                    data: {
                                      'status_verifikasi': 'ditolak',
                                      'alasan_penolakan': reasonCtrl.text.trim(),
                                    },
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: AppColors.warning,
                                        content: Text('Absensi ditolak dan dicatat di audit log.'),
                                      ),
                                    );
                                  }
                                  await _load();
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
                        label: Text(busy ? 'Memproses...' : 'Tolak absensi'),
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

  Widget _buildDistanceBadge(AttendanceModel item) {
    if (item.terindikasiFakeGps) {
      return const StatusBadge(label: 'Terindikasi lokasi palsu', semanticKey: 'lokasi_palsu');
    }
    if (item.dalamRadius == false) {
      return StatusBadge(
        label: 'Di luar radius · ${formatDistance(item.jarakMasukMeter)}',
        semanticKey: 'di_luar_radius',
      );
    }
    return StatusBadge(
      label: 'Dalam radius · ${formatDistance(item.jarakMasukMeter ?? 0)}',
      semanticKey: 'dalam_radius',
    );
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(adminSearchQueryProvider);
    final pendingCount = _allRecords.where((a) => a.statusVerifikasi == 'menunggu').length;
    final doneCount = _allRecords.where((a) => a.statusVerifikasi != 'menunggu').length;
    final list = _filteredList(search);

    AttendanceModel? selected;
    if (list.isNotEmpty) {
      selected = list.where((e) => e.id == _selectedId).firstOrNull ?? list.first;
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SectionHeader(
            title: 'Verifikasi Lokasi & Foto',
            subtitle: 'Verifikasi bukti absensi dan foto yang diambil melalui Wayconet mobile.',
          ),
          const SizedBox(height: 16),

          FigmaUnderlineTabs(
            activeKey: _tab,
            onChanged: (k) => setState(() {
              _tab = k;
              _ensureSelection();
            }),
            tabs: [
              UnderlineTabItem(key: 'menunggu', label: 'Menunggu', count: pendingCount),
              UnderlineTabItem(key: 'selesai', label: 'Selesai hari ini', count: doneCount),
            ],
          ),
          const SizedBox(height: 16),

          if (_loading)
            const WayconetSkeletonList(itemCount: 4, itemHeight: 86)
          else if (list.isEmpty)
            const WayconetCard(
              child: EmptyStateView(
                icon: LucideIcons.shieldCheck,
                message: 'Tidak ada antrean verifikasi pada tab ini.',
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 820;
                final queuePane = _buildQueuePane(list, selected!);
                final detailPane = _buildDetailPane(selected);

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 310, child: queuePane),
                      const SizedBox(width: 18),
                      Expanded(child: detailPane),
                    ],
                  );
                }
                return Column(
                  children: [
                    queuePane,
                    const SizedBox(height: 16),
                    detailPane,
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildQueuePane(List<AttendanceModel> list, AttendanceModel selected) {
    return Column(
      children: list.map((item) {
        final isSel = item.id == selected.id;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: WayconetCard(
            padding: const EdgeInsets.all(14),
            interactive: true,
            onTap: () => setState(() {
              _selectedId = item.id;
              _mediaMode = 'masuk';
            }),
            color: isSel ? AppColors.bgSelected : AppColors.bgSurface,
            borderColor: isSel ? AppColors.actionPrimary : AppColors.borderDefault,
            borderWidth: isSel ? 1.5 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InitialsAvatar(name: item.namaTeknisi, radius: 17),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.namaTeknisi,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                                color: AppColors.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            formatTimeOnly(item.jamMasuk),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textTertiary,
                              fontFeatures: AppTextStyles.tabularFeatures,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _buildDistanceBadge(item),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDetailPane(AttendanceModel item) {
    final isKeluar = _mediaMode == 'keluar' && item.jamKeluar != null;
    final activeLat = isKeluar ? item.latKeluar : item.latMasuk;
    final activeLng = isKeluar ? item.longKeluar : item.longMasuk;
    final activeAcc = isKeluar ? item.akurasiGpsKeluar : item.akurasiGpsMasuk;
    final activeDist = isKeluar ? item.jarakKeluarMeter : item.jarakMasukMeter;
    final activeTime = isKeluar ? item.jamKeluar : item.jamMasuk;
    final activePhotoUrl = isKeluar ? item.fotoKeluarUrl : item.fotoMasukUrl;

    final shiftStr = item.shiftTugas != null
        ? '${item.shiftTugas!.namaShift} ${item.shiftTugas!.jamMulaiShort}–${item.shiftTugas!.jamSelesaiShort}'
        : 'Shift Pagi 07.00–15.00';

    return WayconetCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              InitialsAvatar(name: item.namaTeknisi, radius: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.namaTeknisi,
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.kodeTeknisi} · $shiftStr · Wilayah ${item.wilayahTugas?.namaWilayah ?? '-'}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: item.statusVerifikasi == 'menunggu' ? 'Menunggu verifikasi' : item.statusVerifikasi,
                semanticKey: item.statusVerifikasi,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 14),

          // Photo / Map Switcher Row
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                _mediaMode == 'peta'
                    ? 'Peta titik koordinat GPS vs radius wilayah tugas'
                    : 'Foto selfie ${isKeluar ? "keluar" : "masuk"} · Diambil melalui Wayconet mobile',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
              ),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderDefault),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MediaPill(
                      label: 'Foto Masuk',
                      active: _mediaMode == 'masuk',
                      onTap: () => setState(() => _mediaMode = 'masuk'),
                    ),
                    if (item.jamKeluar != null)
                      _MediaPill(
                        label: 'Foto Keluar',
                        active: _mediaMode == 'keluar',
                        onTap: () => setState(() => _mediaMode = 'keluar'),
                      ),
                    _MediaPill(
                      label: 'Peta Radius',
                      active: _mediaMode == 'peta',
                      onTap: () => setState(() => _mediaMode = 'peta'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Dark Selfie Photo Viewer with GPS Watermark OR Interactive Radius Map
          if (_mediaMode == 'peta')
            _buildVerificationMap(item, activeLat, activeLng)
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 270,
                color: AppColors.bgInverse,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (activePhotoUrl != null && activePhotoUrl.isNotEmpty)
                      Image.network(
                        activePhotoUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _photoPlaceholder(),
                      )
                    else
                      _photoPlaceholder(),
                    // Bottom gradient for crisp watermark readability
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 76,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.72)],
                          ),
                        ),
                      ),
                    ),
                    // Monospace GPS & Server Timestamp Watermark (exact Figma Image 3 detail!)
                    Positioned(
                      left: 14,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatDateTimeWib(activeTime),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${activeLat?.toStringAsFixed(4) ?? '-'}, ${activeLng?.toStringAsFixed(4) ?? '-'}  ·  ± ${(activeAcc ?? 9).toStringAsFixed(0)} m',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),

          // 3x2 Metadata Grid (matches Figma Image 3)
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 520 ? 3 : 2;
              final itemW = (constraints.maxWidth - (cols - 1) * 14) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: itemW,
                    child: _MetaItem(
                      label: 'Waktu server',
                      value: formatTimeOnly(activeTime, withWib: true, withSeconds: true),
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _MetaItem(
                      label: 'Koordinat',
                      value: activeLat != null
                          ? '${activeLat.toStringAsFixed(4)}, ${activeLng!.toStringAsFixed(4)}'
                          : '-',
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _MetaItem(
                      label: 'Akurasi GPS',
                      value: activeAcc != null ? '± ${activeAcc.toStringAsFixed(0)} m' : '± 9 m',
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _MetaItem(
                      label: 'Jarak ke titik tugas',
                      value: activeDist != null
                          ? '${formatDistance(activeDist)} (batas ${item.batasRadiusMeter} m)'
                          : '-',
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Deteksi lokasi palsu',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                        ),
                        const SizedBox(height: 5),
                        StatusBadge(
                          label: item.terindikasiFakeGps ? 'Terindikasi' : 'Lolos',
                          semanticKey: item.terindikasiFakeGps ? 'lokasi_palsu' : 'lolos',
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _MetaItem(
                      label: 'Aplikasi',
                      value: item.infoPerangkat,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Contextual Alert Banner
          if (item.terindikasiFakeGps)
            const _CalloutBanner(
              bg: AppColors.dangerBg,
              fg: AppColors.danger,
              icon: LucideIcons.triangleAlert,
              text:
                  'Terdeteksi anomali lokasi / indikasi Fake GPS pada catatan absensi ini. Disarankan menolak verifikasi.',
            )
          else if (item.terlambatMenit > 0)
            _CalloutBanner(
              bg: AppColors.warningBg,
              fg: AppColors.warning,
              icon: LucideIcons.clock,
              text:
                  'Absen masuk tercatat ${item.terlambatMenit} menit setelah jadwal shift dimulai.',
            )
          else if (item.dalamRadius == false)
            _CalloutBanner(
              bg: AppColors.warningBg,
              fg: AppColors.warning,
              icon: LucideIcons.mapPin,
              text:
                  'Koordinat absensi berada di luar radius ${item.batasRadiusMeter} m dari titik tugas ${item.wilayahTugas?.namaWilayah ?? ''}.',
            ),

          if (item.alasanPenolakan != null && item.alasanPenolakan!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _CalloutBanner(
              bg: AppColors.dangerBg,
              fg: AppColors.danger,
              icon: LucideIcons.circleX,
              text:
                  'Ditolak oleh ${item.namaVerifikator ?? "Admin"}: ${item.alasanPenolakan}',
            ),
          ],

          const SizedBox(height: 18),

          // Action Row
          if (item.statusVerifikasi == 'menunggu')
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.danger.withValues(alpha: 0.45)),
                  ),
                  onPressed: _submitting ? null : () => _openRejectModal(item),
                  icon: const Icon(LucideIcons.x, size: 15),
                  label: const Text('Tolak'),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _submitting ? null : () => _approve(item),
                  icon: const Icon(LucideIcons.check, size: 15),
                  label: Text(_submitting ? 'Menyimpan...' : 'Setujui lokasi'),
                ),
              ],
            )
          else
            Row(
              children: [
                const Icon(
                  LucideIcons.shieldCheck,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Diverifikasi oleh ${item.namaVerifikator ?? 'Admin'}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _photoPlaceholder() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.camera,
            size: 42,
            color: Colors.white.withValues(alpha: 0.28),
          ),
          const SizedBox(height: 8),
          Text(
            'Foto selfie belum diunggah',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationMap(AttendanceModel item, double? lat, double? lng) {
    final techPoint = LatLng(lat ?? -7.3384, lng ?? 112.7956);
    final wilayah = item.wilayahTugas;
    final wilayahPoint = wilayah != null ? LatLng(wilayah.latitude, wilayah.longitude) : null;

    return SizedBox(
      height: 270,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: FlutterMap(
          options: MapOptions(initialCenter: techPoint, initialZoom: 14.5),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'id.wayconet.app',
            ),
            if (wilayahPoint != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: wilayahPoint,
                    radius: (wilayah!.radiusMeter).toDouble(),
                    useRadiusInMeter: true,
                    color: AppColors.actionPrimary.withValues(alpha: 0.16),
                    borderColor: AppColors.actionPrimary,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                Marker(
                  point: techPoint,
                  width: 36,
                  height: 36,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.dangerDot,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: AppShadows.cardHover,
                    ),
                    child: const Icon(
                      LucideIcons.mapPin,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
                if (wilayahPoint != null)
                  Marker(
                    point: wilayahPoint,
                    width: 32,
                    height: 32,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.actionPrimary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: AppShadows.card,
                      ),
                      child: const Icon(
                        LucideIcons.crosshair,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _MediaPill({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.bgSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: active ? AppShadows.card : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppColors.actionPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final String label;
  final String value;

  const _MetaItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            fontFeatures: AppTextStyles.tabularFeatures,
          ),
        ),
      ],
    );
  }
}

class _CalloutBanner extends StatelessWidget {
  final Color bg;
  final Color fg;
  final IconData icon;
  final String text;

  const _CalloutBanner({
    required this.bg,
    required this.fg,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
