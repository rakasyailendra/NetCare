import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/admin_providers.dart';

/// Matches Figma Image 11: Tiket & Penugasan (Master-Detail + Proximity On-Duty Assignment + Manual Ticket + SLA Timeline).
class AdminTicketAssignPage extends ConsumerStatefulWidget {
  const AdminTicketAssignPage({super.key});

  @override
  ConsumerState<AdminTicketAssignPage> createState() => _AdminTicketAssignPageState();
}

class _AdminTicketAssignPageState extends ConsumerState<AdminTicketAssignPage> {
  String _statusTab = 'baru'; // baru | ditugaskan | dikerjakan | selesai
  String _priorityFilter = ''; // '' | tinggi | sedang | rendah
  bool _loading = true;
  bool _loadingTechs = false;
  bool _assigning = false;

  List<TicketModel> _tickets = [];
  List<TechnicianAvailableModel> _technicians = [];
  Map<String, int> _counts = {
    'baru': 0,
    'ditugaskan': 0,
    'dikerjakan': 0,
    'selesai': 0,
    'melewati_batas_respons': 0,
  };
  int? _selectedTicketId;
  int? _selectedTechId;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{'status': _statusTab};
      if (_priorityFilter.isNotEmpty) params['prioritas'] = _priorityFilter;

      final res = await ref.read(dioProvider).get('/tickets', queryParameters: params);
      final body = res.data as Map<String, dynamic>;
      final countsMap = body['counts'] as Map<String, dynamic>? ?? {};
      final list = (body['data'] as List? ?? [])
          .map((e) => TicketModel.fromJson(e as Map<String, dynamic>))
          .toList();

      int? nextSel = _selectedTicketId;
      if (list.isEmpty) {
        nextSel = null;
      } else if (nextSel == null || !list.any((t) => t.id == nextSel)) {
        nextSel = list.first.id;
      }

      setState(() {
        _tickets = list;
        _counts = {
          'baru': (countsMap['baru'] as num?)?.toInt() ?? 0,
          'ditugaskan': (countsMap['ditugaskan'] as num?)?.toInt() ?? 0,
          'dikerjakan': (countsMap['dikerjakan'] as num?)?.toInt() ?? 0,
          'selesai': (countsMap['selesai'] as num?)?.toInt() ?? 0,
          'melewati_batas_respons': (countsMap['melewati_batas_respons'] as num?)?.toInt() ?? 0,
        };
        _selectedTicketId = nextSel;
        _loading = false;
      });

      if (nextSel != null) {
        await _loadTechniciansForTicket(nextSel);
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(extractApiError(e))));
      }
    }
  }

  Future<void> _loadTechniciansForTicket(int ticketId) async {
    setState(() => _loadingTechs = true);
    try {
      final res = await ref.read(dioProvider).get(
        '/technicians/available',
        queryParameters: {'ticket_id': ticketId},
      );
      final list = (res.data['data'] as List? ?? [])
          .map((e) => TechnicianAvailableModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final firstOnDuty = list.where((t) => t.isOnDutyToday).firstOrNull;
      if (mounted) {
        setState(() {
          _technicians = list;
          _selectedTechId = firstOnDuty?.id;
          _loadingTechs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingTechs = false);
    }
  }

  Future<void> _assignTicket(TicketModel ticket) async {
    if (_selectedTechId == null) return;
    setState(() => _assigning = true);
    try {
      await ref.read(dioProvider).post(
        '/tickets/${ticket.id}/assign',
        data: {'id_teknisi': _selectedTechId},
      );
      final techName = _technicians.where((t) => t.id == _selectedTechId).firstOrNull?.nama ?? 'teknisi';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Tiket ${ticket.nomorTiket} berhasil ditugaskan ke $techName.'),
          ),
        );
      }
      await _loadTickets();
      ref.read(adminSummaryProvider.notifier).refresh(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _assigning = false);
    }
  }

  Future<void> _openManualTicketModal() async {
    List<CustomerOptionModel> customers = [];
    try {
      final res = await ref.read(dioProvider).get('/customers');
      customers = (res.data['data'] as List? ?? [])
          .map((e) => CustomerOptionModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
        );
      }
      return;
    }
    if (customers.isEmpty || !mounted) return;

    int selectedCustomerId = customers.first.id;
    String jenis = 'gangguan';
    String prioritas = 'tinggi';
    final judulCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WayconetDialogHeader(
                    title: 'Buat tiket manual',
                    subtitle:
                        'Catat laporan gangguan dari panggilan telepon atau WhatsApp pelanggan ke sistem.',
                    icon: LucideIcons.ticket,
                    onClose: saving ? null : () => Navigator.pop(ctx),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: selectedCustomerId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Pelanggan'),
                    items: customers
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text('${c.nama} — ${c.wilayah} (${c.paket})', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) => setDlg(() => selectedCustomerId = v!),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: jenis,
                          decoration: const InputDecoration(labelText: 'Jenis'),
                          items: const [
                            DropdownMenuItem(value: 'gangguan', child: Text('Gangguan')),
                            DropdownMenuItem(value: 'perbaikan', child: Text('Perbaikan')),
                            DropdownMenuItem(value: 'relokasi', child: Text('Relokasi')),
                            DropdownMenuItem(value: 'instalasi', child: Text('Instalasi')),
                          ],
                          onChanged: (v) => setDlg(() => jenis = v ?? 'gangguan'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: prioritas,
                          decoration: const InputDecoration(labelText: 'Prioritas'),
                          items: const [
                            DropdownMenuItem(value: 'tinggi', child: Text('Tinggi (SLA 30m)')),
                            DropdownMenuItem(value: 'sedang', child: Text('Sedang (SLA 45m)')),
                            DropdownMenuItem(value: 'rendah', child: Text('Rendah (SLA 60m)')),
                          ],
                          onChanged: (v) => setDlg(() => prioritas = v ?? 'sedang'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: judulCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ringkasan Kendala',
                      hintText: 'Contoh: Internet mati total (LOS merah)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Detail Keluhan Pelanggan',
                      hintText: 'Tuliskan kronologi atau gejala gangguan...',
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
                                if (judulCtrl.text.trim().length < 3 || descCtrl.text.trim().length < 5) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppColors.danger,
                                      content: Text('Ringkasan dan detail keluhan wajib diisi.'),
                                    ),
                                  );
                                  return;
                                }
                                setDlg(() => saving = true);
                                try {
                                  await ref.read(dioProvider).post('/tickets/manual', data: {
                                    'id_pelanggan': selectedCustomerId,
                                    'jenis': jenis,
                                    'prioritas': prioritas,
                                    'judul': judulCtrl.text.trim(),
                                    'deskripsi': descCtrl.text.trim(),
                                  });
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: AppColors.success,
                                        content: Text('Tiket manual berhasil dibuat.'),
                                      ),
                                    );
                                  }
                                  setState(() => _statusTab = 'baru');
                                  await _loadTickets();
                                  ref.read(adminSummaryProvider.notifier).refresh(silent: true);
                                } catch (e) {
                                  setDlg(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
                                    );
                                  }
                                }
                              },
                        child: Text(saving ? 'Menyimpan...' : 'Buat tiket'),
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

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(adminSearchQueryProvider).trim().toLowerCase();
    final filtered = _tickets.where((t) {
      if (search.isEmpty) return true;
      return t.nomorTiket.toLowerCase().contains(search) ||
          t.judul.toLowerCase().contains(search) ||
          t.namaPelanggan.toLowerCase().contains(search) ||
          t.wilayahPelanggan.toLowerCase().contains(search);
    }).toList();

    final selected = filtered.where((t) => t.id == _selectedTicketId).firstOrNull ??
        (filtered.isNotEmpty ? filtered.first : null);

    return RefreshIndicator(
      onRefresh: _loadTickets,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionHeader(
            title: 'Tiket & Penugasan',
            subtitle: 'Laporan gangguan dari aplikasi pelanggan masuk ke sini. Tugaskan ke teknisi on-duty terdekat.',
            trailing: OutlinedButton.icon(
              onPressed: _openManualTicketModal,
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Buat tiket manual'),
            ),
          ),
          const SizedBox(height: 16),

          FigmaUnderlineTabs(
            activeKey: _statusTab,
            onChanged: (k) {
              setState(() => _statusTab = k);
              _loadTickets();
            },
            tabs: [
              UnderlineTabItem(key: 'baru', label: 'Belum ditugaskan', count: _counts['baru']),
              UnderlineTabItem(key: 'ditugaskan', label: 'Ditugaskan', count: _counts['ditugaskan']),
              UnderlineTabItem(key: 'dikerjakan', label: 'Dikerjakan', count: _counts['dikerjakan']),
              UnderlineTabItem(key: 'selesai', label: 'Selesai', count: _counts['selesai']),
            ],
            trailing: PopupMenuButton<String>(
              tooltip: 'Filter Prioritas',
              icon: Icon(
                LucideIcons.slidersHorizontal,
                size: 17,
                color: _priorityFilter.isEmpty
                    ? AppColors.textSecondary
                    : AppColors.actionPrimary,
              ),
              onSelected: (val) {
                setState(() => _priorityFilter = val);
                _loadTickets();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: '', child: Text('Semua prioritas')),
                PopupMenuItem(value: 'tinggi', child: Text('Prioritas Tinggi')),
                PopupMenuItem(value: 'sedang', child: Text('Prioritas Sedang')),
                PopupMenuItem(value: 'rendah', child: Text('Prioritas Rendah')),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_loading)
            const WayconetSkeletonList(itemCount: 4, itemHeight: 84)
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                final leftPane = _buildTicketsTable(filtered, selected);
                final rightPane = selected != null
                    ? _buildAssignmentPanel(selected)
                    : const WayconetCard(
                        child: EmptyStateView(message: 'Pilih tiket di sebelah kiri untuk melihat detail atau menugaskan teknisi.'),
                      );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 60, child: leftPane),
                      const SizedBox(width: 18),
                      Expanded(flex: 40, child: rightPane),
                    ],
                  );
                }
                return Column(
                  children: [
                    leftPane,
                    const SizedBox(height: 16),
                    rightPane,
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTicketsTable(List<TicketModel> list, TicketModel? selected) {
    if (list.isEmpty) {
      return const WayconetCard(
        child: EmptyStateView(message: 'Tidak ada tiket pada status ini.'),
      );
    }

    final overdue = _counts['melewati_batas_respons'] ?? 0;

    return WayconetCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 590),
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
                        SizedBox(width: 185, child: _THead('TIKET')),
                        SizedBox(width: 130, child: _THead('PELANGGAN')),
                        SizedBox(width: 118, child: _THead('WILAYAH')),
                        SizedBox(width: 82, child: _THead('MENUNGGU')),
                        SizedBox(width: 90, child: _THead('PRIORITAS')),
                      ],
                    ),
                  ),
                  ...list.map((t) {
                    final isSel = t.id == selected?.id;
                    final isLateWait = t.status == 'baru' && t.menungguMenit > 30;
                    return Container(
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
                      ),
                      child: WayconetHoverTile(
                        showBorder: false,
                        radius: 0,
                        selected: isSel,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        onTap: () {
                          setState(() => _selectedTicketId = t.id);
                          _loadTechniciansForTicket(t.id);
                        },
                        child: Row(
                          children: [
                            SizedBox(
                              width: 185,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.nomorTiket,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: AppTextStyles.tabularFeatures,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    t.judul,
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 130,
                              child: Text(
                                t.namaPelanggan,
                                style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(
                              width: 118,
                              child: Text(
                                t.wilayahPelanggan,
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(
                              width: 82,
                              child: Text(
                                formatWaitingMinutes(t.menungguMenit),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isLateWait ? FontWeight.w600 : FontWeight.w500,
                                  color: isLateWait ? AppColors.warning : AppColors.textSecondary,
                                  fontFeatures: AppTextStyles.tabularFeatures,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 90,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: StatusBadge(label: t.prioritas),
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

          if (_statusTab == 'baru' && overdue > 0)
            Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.clock, size: 15, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$overdue tiket menunggu lebih dari 30 menit (batas respons).',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.warning),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAssignmentPanel(TicketModel ticket) {
    final canAssign = ticket.status == 'baru' || ticket.status == 'ditugaskan';
    final selectedTech = _technicians.where((t) => t.id == _selectedTechId).firstOrNull;

    return WayconetCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                ticket.nomorTiket,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textTertiary),
              ),
              const Spacer(),
              if (ticket.slaBreached) ...[
                const StatusBadge(label: 'Breached', semanticKey: 'breached'),
                const SizedBox(width: 6),
              ],
              StatusBadge(label: ticket.prioritas),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ticket.judul,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            '${ticket.namaPelanggan} · ${ticket.alamatPelanggan} · ${ticket.paketPelanggan}',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 12),

          // Quoted description box (exact match to Figma Image 11)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.bgSubtle,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.fileText, size: 14, color: AppColors.textTertiary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '"${ticket.deskripsi}"',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (canAssign) ...[
            Row(
              children: [
                const Text(
                  'Pilih teknisi',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  '${ticket.wilayahPelanggan} & sekitar',
                  style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingTechs)
              const WayconetSkeletonList(itemCount: 3, itemHeight: 68)
            else
              ..._technicians.take(6).map((tech) {
                final onDuty = tech.isOnDutyToday;
                final isSel = onDuty && _selectedTechId == tech.id;
                final distLabel = tech.jarakKm != null
                    ? '${tech.jarakKm!.toStringAsFixed(1).replaceAll('.', ',')} km'
                    : (tech.wilayahHariIni ?? '-');
                final loadLabel = tech.tiketAktifCount == 0
                    ? 'belum ada tiket'
                    : '${tech.tiketAktifCount} tiket aktif';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onDuty
                        ? () => setState(() => _selectedTechId = tech.id)
                        : () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.warning,
                                content: Text(
                                  '${tech.nama} tidak dapat ditugaskan: ${tech.alasanTidakTersedia ?? "Off-duty"} (KF-06).',
                                ),
                              ),
                            );
                          },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSel
                            ? AppColors.bgSelected
                            : (onDuty ? AppColors.bgSurface : AppColors.bgSubtle),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSel ? AppColors.actionPrimary : AppColors.borderDefault,
                          width: isSel ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          onDuty
                              ? AnimatedContainer(
                                  duration: AppMotion.fast,
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSel ? AppColors.actionPrimary : Colors.transparent,
                                    border: Border.all(
                                      color: isSel ? AppColors.actionPrimary : AppColors.borderStrong,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: isSel
                                      ? const Icon(LucideIcons.check, size: 11, color: Colors.white)
                                      : null,
                                )
                              : const Icon(
                                  LucideIcons.lock,
                                  size: 15,
                                  color: AppColors.textDisabled,
                                ),
                          const SizedBox(width: 10),
                          InitialsAvatar(
                            name: tech.nama,
                            radius: 15,
                            bgColor: onDuty ? AppColors.actionPrimaryMuted : AppColors.bgMuted,
                            fgColor: onDuty ? AppColors.actionPrimaryText : AppColors.textDisabled,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        tech.nama,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: onDuty ? AppColors.textPrimary : AppColors.textDisabled,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (tech.terdekat && onDuty) ...[
                                      const SizedBox(width: 6),
                                      const StatusBadge(
                                        label: 'Terdekat',
                                        semanticKey: 'terdekat',
                                        showDot: false,
                                        fontSize: 10.5,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  onDuty
                                      ? 'On-duty · $distLabel · $loadLabel'
                                      : (tech.alasanTidakTersedia ?? 'Off-duty'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: onDuty ? AppColors.textTertiary : AppColors.textDisabled,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 6),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.info, size: 14, color: AppColors.textTertiary),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Hanya teknisi yang sudah absen masuk dan sedang bertugas yang bisa dipilih.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textTertiary, height: 1.35),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                onPressed: (_assigning || selectedTech == null) ? null : () => _assignTicket(ticket),
                icon: const Icon(LucideIcons.send, size: 15),
                label: Text(
                  _assigning
                      ? 'Menugaskan...'
                      : (selectedTech != null
                          ? 'Tugaskan ke ${selectedTech.nama}'
                          : 'Tidak ada teknisi on-duty'),
                ),
              ),
            ),
          ],

          // Riwayat Penanganan Timeline & Foto Bukti (per UTS Report)
          if (ticket.riwayat.isNotEmpty) ...[
            if (canAssign) const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            const Text(
              'Riwayat Penanganan & SLA',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ...ticket.riwayat.map(
              (step) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.actionPrimary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${step.tahap} (${step.aktor})',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    Text(
                      formatDateTime(step.waktu),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ),
            ),
            if (ticket.catatanPenyelesaian != null && ticket.catatanPenyelesaian!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Catatan Teknisi: ${ticket.catatanPenyelesaian}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.success, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            if (ticket.fotoBuktiUrl != null && ticket.fotoBuktiUrl!.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Foto Bukti Selesai', style: TextStyle(fontSize: 12, color: AppColors.textTertiary)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 150,
                  child: Image.network(
                    ticket.fotoBuktiUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: AppColors.bgMuted,
                      alignment: Alignment.center,
                      child: const Text('Foto bukti tersimpan di server', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _THead extends StatelessWidget {
  final String text;
  const _THead(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTextStyles.tableHeader);
  }
}
