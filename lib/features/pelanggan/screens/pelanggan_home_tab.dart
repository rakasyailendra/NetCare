import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class PelangganHomeTab extends ConsumerStatefulWidget {
  const PelangganHomeTab({super.key});

  @override
  ConsumerState<PelangganHomeTab> createState() => _PelangganHomeTabState();
}

class _PelangganHomeTabState extends ConsumerState<PelangganHomeTab> {
  final _formKey = GlobalKey<FormState>();
  final _judulCtrl = TextEditingController();
  final _deskripsiCtrl = TextEditingController();
  String _jenis = 'gangguan';
  String _prioritas = 'tinggi';
  bool _loading = true;
  bool _submitting = false;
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
    _judulCtrl.dispose();
    _deskripsiCtrl.dispose();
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
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(extractApiError(e))));
        }
      }
    }
  }

  Future<void> _submitTicket() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final res = await ref.read(dioProvider).post('/tickets', data: {
        'jenis': _jenis,
        'prioritas': _prioritas,
        if (_judulCtrl.text.trim().isNotEmpty) 'judul': _judulCtrl.text.trim(),
        'deskripsi': _deskripsiCtrl.text.trim(),
      });
      final created = TicketModel.fromJson(res.data['data'] as Map<String, dynamic>);
      _judulCtrl.clear();
      _deskripsiCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Laporan dibuat! Nomor Tiket: ${created.nomorTiket}'),
          ),
        );
      }
      ref.read(pelangganDataVersionProvider.notifier).state++;
      await _loadTickets();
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

  void _openTicketDetail(TicketModel t) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.nomorTiket,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textTertiary),
                    ),
                  ),
                  StatusBadge(label: t.prioritas),
                  const SizedBox(width: 6),
                  StatusBadge(label: t.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(t.judul, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(t.deskripsi, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.namaTeknisi != null
                          ? 'Teknisi Penanggung Jawab: ${t.namaTeknisi}'
                          : 'Status: Menunggu penugasan teknisi on-duty dari Admin',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    if (t.catatanPenyelesaian != null && t.catatanPenyelesaian!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Catatan Penyelesaian: ${t.catatanPenyelesaian}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.success, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
              if (t.riwayat.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('Progres Penanganan Real-Time', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 8),
                ...t.riwayat.map(
                  (step) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: AppColors.actionPrimary, shape: BoxShape.circle),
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
                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (t.fotoBuktiUrl != null && t.fotoBuktiUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Foto Bukti Penyelesaian dari Teknisi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 180,
                    child: Image.network(
                      t.fotoBuktiUrl!,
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
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pelanggan = ref.watch(authProvider).user?.pelanggan;

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(authProvider.notifier).refreshMe();
        ref.read(pelangganDataVersionProvider.notifier).state++;
      await _loadTickets();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Subscription Summary Hero Card (Figma dark teal hero)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.brandHero,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.brandHeroAccent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(LucideIcons.router, color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pelanggan?.paket?.namaPaket ?? 'Layanan Internet Wayconet',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${pelanggan?.paket?.kecepatanMbps ?? 0} Mbps · ${formatRupiah(pelanggan?.paket?.harga ?? 0)}/bln',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    if (pelanggan != null) StatusBadge(label: pelanggan.statusLangganan),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${pelanggan?.wilayah?.namaWilayah ?? '-'} · ${pelanggan?.alamat ?? '-'}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Report Outage Form
          WayconetCard(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Lapor Gangguan / Layanan',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Laporan langsung masuk ke Admin Dashboard untuk ditugaskan ke teknisi terdekat.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _jenis,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Jenis Laporan'),
                          items: const [
                            DropdownMenuItem(value: 'gangguan', child: Text('Gangguan / LOS')),
                            DropdownMenuItem(value: 'perbaikan', child: Text('Perbaikan / Lambat')),
                            DropdownMenuItem(value: 'relokasi', child: Text('Relokasi Modem')),
                            DropdownMenuItem(value: 'instalasi', child: Text('Instalasi / Upgrade')),
                          ],
                          onChanged: (v) => setState(() {
                            _jenis = v ?? 'gangguan';
                            _prioritas = _jenis == 'gangguan' ? 'tinggi' : 'sedang';
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 135,
                        child: DropdownButtonFormField<String>(
                          initialValue: _prioritas,
                          decoration: const InputDecoration(labelText: 'Prioritas'),
                          items: const [
                            DropdownMenuItem(value: 'tinggi', child: Text('Tinggi')),
                            DropdownMenuItem(value: 'sedang', child: Text('Sedang')),
                            DropdownMenuItem(value: 'rendah', child: Text('Rendah')),
                          ],
                          onChanged: (v) => setState(() => _prioritas = v ?? 'sedang'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _judulCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ringkasan Kendala',
                      hintText: 'Contoh: Internet mati total / Lampu LOS merah',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _deskripsiCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi Detail',
                      hintText: 'Ceritakan kondisi modem atau koneksi Anda...',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().length < 5) ? 'Deskripsi minimal 5 karakter' : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 45,
                    child: ElevatedButton.icon(
                      onPressed: _submitting ? null : _submitTicket,
                      icon: const Icon(LucideIcons.send, size: 15),
                      label: Text(_submitting ? 'Mengirim...' : 'Kirim Laporan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Status Tiket Anda (Real-Time)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Muat Ulang Tiket',
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                onPressed: _loadTickets,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_loading)
            const WayconetSkeletonList(itemCount: 3, itemHeight: 102)
          else if (_tickets.isEmpty)
            const WayconetCard(child: EmptyStateView(message: 'Belum ada laporan gangguan.'))
          else
            ..._tickets.map(
              (t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WayconetCard(
                  padding: const EdgeInsets.all(16),
                  interactive: true,
                  onTap: () => _openTicketDetail(t),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.nomorTiket,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                                color: AppColors.textTertiary,
                                fontFeatures: AppTextStyles.tabularFeatures,
                              ),
                            ),
                          ),
                          StatusBadge(label: t.prioritas),
                          const SizedBox(width: 6),
                          StatusBadge(label: t.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(t.judul, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(t.deskripsi, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      if (t.catatanPenyelesaian != null && t.catatanPenyelesaian!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Penyelesaian: ${t.catatanPenyelesaian}',
                          style: const TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w600),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(LucideIcons.wrench, size: 14, color: AppColors.textTertiary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              t.namaTeknisi != null
                                  ? 'Teknisi: ${t.namaTeknisi}'
                                  : 'Menunggu penugasan teknisi on-duty',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ),
                          const Text(
                            'Lihat Detail →',
                            style: TextStyle(fontSize: 11.5, color: AppColors.actionPrimary, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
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
