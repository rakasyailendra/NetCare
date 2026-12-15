import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';

class TeknisiTicketsTab extends ConsumerStatefulWidget {
  const TeknisiTicketsTab({super.key});

  @override
  ConsumerState<TeknisiTicketsTab> createState() => _TeknisiTicketsTabState();
}

class _TeknisiTicketsTabState extends ConsumerState<TeknisiTicketsTab> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String _statusFilter = '';
  String _searchQuery = '';
  int? _startingTicketId;
  List<TicketModel> _tickets = [];
  Timer? _polling;

  @override
  void initState() {
    super.initState();
    _loadTickets();
    _polling = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) _loadTickets(silent: true);
    });
  }

  @override
  void dispose() {
    _polling?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTickets({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await ref.read(dioProvider).get('/tickets');
      final list = (res.data['data'] as List? ?? [])
          .map((e) => TicketModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted) {
        setState(() {
          _tickets = list;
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

  Future<void> _quickStartTicket(TicketModel ticket) async {
    if (_startingTicketId != null) return;
    setState(() => _startingTicketId = ticket.id);
    try {
      await ref.read(dioProvider).patch('/tickets/${ticket.id}/start');
      ref.read(teknisiDataVersionProvider.notifier).state++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Tiket ${ticket.nomorTiket} mulai dikerjakan. Waktu respons tercatat!'),
          ),
        );
      }
      await _loadTickets(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _startingTicketId = null);
    }
  }

  Future<void> _copyAddress(TicketModel ticket) async {
    await Clipboard.setData(
      ClipboardData(text: '${ticket.namaPelanggan} — ${ticket.alamatPelanggan}, ${ticket.wilayahPelanggan}'),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Alamat pelanggan disalin ke clipboard.'),
        ),
      );
    }
  }

  Future<void> _openTicketDetail(TicketModel ticket) async {
    final picker = ImagePicker();
    final catatanCtrl = TextEditingController(text: ticket.catatanPenyelesaian ?? '');
    Uint8List? proofBytes;
    String? proofName;
    bool busy = false;

    const quickNotes = [
      'Splicing kabel FO selesai, redaman normal & koneksi stabil.',
      'Ganti konektor/patch cord bermasalah, internet sudah normal.',
      'Konfigurasi ulang & restart ONT selesai, speed sesuai paket.',
      'Instalasi/relokasi perangkat selesai dan telah diuji bersama pelanggan.',
    ];

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.bgSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pickProof(ImageSource src) async {
              try {
                final img = await picker.pickImage(source: src, maxWidth: 1200, imageQuality: 82);
                if (img != null) {
                  final b = await img.readAsBytes();
                  setSheetState(() {
                    proofBytes = b;
                    proofName = img.name;
                  });
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: AppColors.danger, content: Text('Gagal memilih foto: $e')),
                  );
                }
              }
            }

            void useDemoProof() {
              const b64 =
                  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
              setSheetState(() {
                proofBytes = base64Decode(b64);
                proofName = 'bukti_selesai_${ticket.nomorTiket}.png';
              });
            }

            Future<void> startTicket() async {
              setSheetState(() => busy = true);
              try {
                await ref.read(dioProvider).patch('/tickets/${ticket.id}/start');
                ref.read(teknisiDataVersionProvider.notifier).state++;
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.success,
                      content: Text('Tiket mulai dikerjakan (waktu respons tercatat & pelanggan diberi notifikasi).'),
                    ),
                  );
                }
                await _loadTickets(silent: true);
              } catch (e) {
                setSheetState(() => busy = false);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                  );
                }
              }
            }

            Future<void> completeTicket() async {
              setSheetState(() => busy = true);
              try {
                final map = <String, dynamic>{};
                if (catatanCtrl.text.trim().isNotEmpty) {
                  map['catatan_penyelesaian'] = catatanCtrl.text.trim();
                }
                if (proofBytes != null) {
                  map['foto_bukti'] = MultipartFile.fromBytes(
                    proofBytes!,
                    filename: proofName ?? 'bukti_selesai.jpg',
                  );
                }
                await ref.read(dioProvider).post(
                      '/tickets/${ticket.id}/complete',
                      data: FormData.fromMap(map),
                    );
                ref.read(teknisiDataVersionProvider.notifier).state++;
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.success,
                      content: Text('Tiket selesai! Bukti & catatan terkirim ke Admin dan Pelanggan.'),
                    ),
                  );
                }
                await _loadTickets(silent: true);
              } catch (e) {
                setSheetState(() => busy = false);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                  );
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.borderStrong,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ticket.nomorTiket,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                        StatusBadge(label: ticket.jenis, fontSize: 10.5),
                        const SizedBox(width: 6),
                        StatusBadge(label: ticket.prioritas, fontSize: 10.5),
                        const SizedBox(width: 6),
                        StatusBadge(label: ticket.status, fontSize: 10.5),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ticket.judul,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    _TicketStepStrip(status: ticket.status),
                    const SizedBox(height: 14),
                    _InfoRow(label: 'Pelanggan', value: '${ticket.namaPelanggan} (${ticket.paketPelanggan})'),
                    _InfoRow(label: 'Wilayah', value: ticket.wilayahPelanggan),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _InfoRow(label: 'Alamat', value: ticket.alamatPelanggan)),
                        IconButton(
                          tooltip: 'Salin Alamat',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(LucideIcons.copy, size: 15, color: AppColors.actionPrimary),
                          onPressed: () => _copyAddress(ticket),
                        ),
                      ],
                    ),
                    _InfoRow(
                      label: 'Target SLA',
                      value:
                          '${ticket.slaTargetMenit} menit${ticket.responseTimeMenit != null ? " · Respons ${ticket.responseTimeMenit} mnt" : ""}${ticket.resolutionTimeMenit != null ? " · Selesai ${ticket.resolutionTimeMenit} mnt" : ""}',
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgSubtle,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Text(
                        '"${ticket.deskripsi}"',
                        style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary),
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (ticket.status == 'ditugaskan')
                      SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: busy ? null : startTicket,
                          icon: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(LucideIcons.play, size: 16),
                          label: Text(busy ? 'Memulai...' : 'Mulai Kerjakan Tiket'),
                        ),
                      ),

                    if (ticket.status == 'dikerjakan') ...[
                      const Text(
                        'Template Catatan Cepat',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: quickNotes
                            .map(
                              (note) => ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  note.length > 34 ? '${note.substring(0, 34)}...' : note,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onPressed: () => setSheetState(() => catatanCtrl.text = note),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: catatanCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Catatan Penyelesaian Pekerjaan',
                          hintText: 'Contoh: Splicing kabel FO selesai, redaman -18 dBm, internet normal.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Foto Bukti Penyelesaian',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (proofBytes != null)
                            TextButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => setSheetState(() {
                                        proofBytes = null;
                                        proofName = null;
                                      }),
                              icon: const Icon(LucideIcons.x, size: 14, color: AppColors.danger),
                              label: const Text('Hapus', style: TextStyle(color: AppColors.danger, fontSize: 12)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: AppColors.bgMuted,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: proofBytes != null ? AppColors.success : AppColors.borderDefault,
                                width: proofBytes != null ? 1.5 : 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: proofBytes != null
                                ? Image.memory(proofBytes!, fit: BoxFit.cover)
                                : const Icon(LucideIcons.camera, size: 22, color: AppColors.textTertiary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: busy ? null : () => pickProof(ImageSource.camera),
                                  icon: const Icon(LucideIcons.camera, size: 15),
                                  label: const Text('Kamera'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: busy ? null : () => pickProof(ImageSource.gallery),
                                  icon: const Icon(LucideIcons.image, size: 15),
                                  label: const Text('Galeri'),
                                ),
                                TextButton.icon(
                                  onPressed: busy ? null : useDemoProof,
                                  icon: const Icon(LucideIcons.sparkles, size: 15),
                                  label: const Text('Foto Demo'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                          onPressed: busy ? null : completeTicket,
                          icon: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(LucideIcons.circleCheck, size: 16),
                          label: Text(busy ? 'Mengirim Bukti...' : 'Selesai & Kirim Bukti'),
                        ),
                      ),
                    ],

                    if (ticket.catatanPenyelesaian != null && ticket.catatanPenyelesaian!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.successBg,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          'Catatan Selesai: ${ticket.catatanPenyelesaian}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],

                    if (ticket.fotoBuktiUrl != null && ticket.fotoBuktiUrl!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Foto Bukti Penyelesaian', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          height: 165,
                          child: Image.network(
                            ticket.fotoBuktiUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppColors.bgMuted,
                              alignment: Alignment.center,
                              child: const Text('Foto bukti tersimpan di server'),
                            ),
                          ),
                        ),
                      ),
                    ],

                    if (ticket.riwayat.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text('Riwayat Tiket', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      ...ticket.riwayat.map(
                        (s) => Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppColors.actionPrimary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${s.tahap} (${s.aktor})',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                              Text(
                                formatDateTime(s.waktu),
                                style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      );
    } finally {
      catatanCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(teknisiDataVersionProvider, (prev, next) {
      if (prev != null && prev != next && mounted) {
        _loadTickets(silent: true);
      }
    });

    final assignedCount = _tickets.where((t) => t.status == 'ditugaskan').length;
    final workingCount = _tickets.where((t) => t.status == 'dikerjakan').length;
    final completedCount = _tickets.where((t) => t.status == 'selesai').length;
    final urgentCount = _tickets
        .where((t) => t.status != 'selesai' && (t.prioritas == 'tinggi' || t.slaBreached))
        .length;

    final filtered = _tickets.where((t) {
      if (_statusFilter.isNotEmpty && t.status != _statusFilter) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return t.nomorTiket.toLowerCase().contains(q) ||
            t.judul.toLowerCase().contains(q) ||
            t.namaPelanggan.toLowerCase().contains(q) ||
            t.wilayahPelanggan.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadTickets,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Summary Strip Card
          WayconetCard(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.ticket, color: AppColors.actionPrimary, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Daftar Tiket Penugasan',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (urgentCount > 0)
                      StatusBadge(label: '$urgentCount prioritas tinggi', semanticKey: 'tinggi'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStatChip(
                        label: 'Ditugaskan',
                        value: '$assignedCount',
                        color: AppColors.info,
                        bg: AppColors.infoBg,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniStatChip(
                        label: 'Dikerjakan',
                        value: '$workingCount',
                        color: AppColors.warning,
                        bg: AppColors.warningBg,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniStatChip(
                        label: 'Selesai',
                        value: '$completedCount',
                        color: AppColors.success,
                        bg: AppColors.successBg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Cari nomor tiket, pelanggan, atau wilayah...',
                    prefixIcon: const Icon(LucideIcons.search, size: 16),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 15),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Filter Tabs with Live Counts
          FigmaUnderlineTabs(
            activeKey: _statusFilter,
            onChanged: (k) => setState(() => _statusFilter = k),
            tabs: [
              UnderlineTabItem(key: '', label: 'Semua', count: _tickets.length),
              UnderlineTabItem(key: 'ditugaskan', label: 'Ditugaskan', count: assignedCount),
              UnderlineTabItem(key: 'dikerjakan', label: 'Dikerjakan', count: workingCount),
              UnderlineTabItem(key: 'selesai', label: 'Selesai', count: completedCount),
            ],
          ),
          const SizedBox(height: 14),

          // 3. Ticket Cards
          if (_loading)
            const WayconetSkeletonList(itemCount: 3, itemHeight: 112)
          else if (filtered.isEmpty)
            WayconetCard(
              child: EmptyStateView(
                icon: LucideIcons.squareCheck,
                message: _tickets.isEmpty
                    ? 'Belum ada tiket penugasan untuk Anda.'
                    : 'Tidak ada tiket pada filter atau pencarian ini.',
              ),
            )
          else
            ...filtered.map((t) {
              final isStarting = _startingTicketId == t.id;
              final borderAccent = t.slaBreached && t.status != 'selesai'
                  ? AppColors.danger
                  : switch (t.status) {
                      'dikerjakan' => AppColors.warningDot,
                      'selesai' => AppColors.successDot,
                      _ => AppColors.actionPrimary,
                    };
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openTicketDetail(t),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: t.status == 'dikerjakan'
                            ? AppColors.actionPrimary.withValues(alpha: 0.45)
                            : AppColors.borderDefault,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(height: 3.5, color: borderAccent),
                        Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      t.nomorTiket,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ),
                                  StatusBadge(label: t.prioritas, fontSize: 10.5),
                                  const SizedBox(width: 6),
                                  StatusBadge(label: t.status, fontSize: 10.5),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                t.judul,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(LucideIcons.users, size: 13, color: AppColors.textSecondary),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      '${t.namaPelanggan} · ${t.paketPelanggan} · ${t.wilayahPelanggan}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(LucideIcons.mapPin, size: 13, color: AppColors.textTertiary),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      t.alamatPelanggan,
                                      style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _copyAddress(t),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                      child: Icon(LucideIcons.copy, size: 14, color: AppColors.actionPrimary),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                t.deskripsi,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 10),
                              _TicketStepStrip(status: t.status),
                              const SizedBox(height: 10),

                              // Footer: SLA + Quick Action
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.clock,
                                    size: 13,
                                    color: t.slaBreached && t.status != 'selesai'
                                        ? AppColors.danger
                                        : AppColors.textTertiary,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      t.status == 'selesai'
                                          ? 'Selesai · ${formatDateTime(t.waktuSelesai)}'
                                          : 'Target SLA ${t.slaTargetMenit} mnt${t.slaBreached ? " (Melewati batas)" : ""}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: t.slaBreached && t.status != 'selesai'
                                            ? AppColors.danger
                                            : AppColors.textTertiary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (t.status == 'ditugaskan') ...[
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      ),
                                      onPressed: isStarting ? null : () => _quickStartTicket(t),
                                      icon: isStarting
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                            )
                                          : const Icon(LucideIcons.play, size: 14),
                                      label: Text(
                                        isStarting ? 'Memulai...' : 'Mulai Kerjakan',
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  ] else if (t.status == 'dikerjakan') ...[
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.success,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      ),
                                      onPressed: () => _openTicketDetail(t),
                                      icon: const Icon(LucideIcons.circleCheck, size: 15),
                                      label: const Text('Selesaikan & Bukti', style: TextStyle(fontSize: 12.5)),
                                    ),
                                  ] else ...[
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: () => _openTicketDetail(t),
                                      child: const Text('Detail & Bukti →', style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                ],
                              ),
                              if (t.status == 'selesai' &&
                                  t.catatanPenyelesaian != null &&
                                  t.catatanPenyelesaian!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: AppColors.successBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Catatan: ${t.catatanPenyelesaian}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color bg;

  const _MiniStatChip({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.05,
              fontFeatures: AppTextStyles.tabularFeatures,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _TicketStepStrip extends StatelessWidget {
  final String status;

  const _TicketStepStrip({required this.status});

  int get _step {
    switch (status) {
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
    const stages = ['Ditugaskan', 'Dikerjakan', 'Selesai'];
    final active = _step;
    return Row(
      children: List.generate(stages.length, (i) {
        final stepNum = i + 1;
        final done = active >= stepNum;
        final isCurrent = active == stepNum;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: done
                            ? (active == 3 ? AppColors.successDot : AppColors.actionPrimary)
                            : AppColors.bgMuted,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stages[i],
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                        color: done ? AppColors.textPrimary : AppColors.textDisabled,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (i < stages.length - 1) const SizedBox(width: 6),
            ],
          ),
        );
      }),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
