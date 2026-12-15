import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/notification_provider.dart';

class NotificationBellButton extends ConsumerWidget {
  final void Function(AppNotificationModel notif)? onTapNotification;

  const NotificationBellButton({
    super.key,
    this.onTapNotification,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsProvider);

    return IconButton(
      tooltip: 'Notifikasi & Instruksi',
      onPressed: () {
        ref.read(notificationsProvider.notifier).refresh(silent: true);
        _showNotificationsSheet(context, ref, onTapNotification);
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(LucideIcons.bell, size: 19, color: AppColors.textSecondary),
          if (state.unreadCount > 0)
            Positioned(
              right: -5,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.dangerDot,
                  borderRadius: BorderRadius.circular(10),
                ),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                child: Text(
                  state.unreadCount > 9 ? '9+' : '${state.unreadCount}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void _showNotificationsSheet(
  BuildContext context,
  WidgetRef ref,
  void Function(AppNotificationModel notif)? onTapNotification,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.bgSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final st = ref.watch(notificationsProvider);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                child: Row(
                  children: [
                    const Icon(LucideIcons.bell, color: AppColors.actionPrimary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Notifikasi & Instruksi (${st.unreadCount} baru)',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTextStyles.tabularFeatures,
                        ),
                      ),
                    ),
                    if (st.unreadCount > 0)
                      TextButton(
                        onPressed: () => ref.read(notificationsProvider.notifier).markAllRead(),
                        child: const Text('Tandai Semua Dibaca'),
                      ),
                    IconButton(
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      onPressed: () => ref.read(notificationsProvider.notifier).refresh(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: st.items.isEmpty
                    ? const EmptyStateView(
                        icon: LucideIcons.bell,
                        message: 'Belum ada notifikasi atau instruksi masuk.',
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(14),
                        itemCount: st.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final n = st.items[idx];
                          final icon = switch (n.tipe) {
                            'absensi' => LucideIcons.fingerprintPattern,
                            'izin' => LucideIcons.fileText,
                            'tiket' => LucideIcons.ticket,
                            'paket' => LucideIcons.router,
                            'pembayaran' => LucideIcons.receiptText,
                            _ => LucideIcons.megaphone,
                          };
                          final accent = switch (n.tipe) {
                            'absensi' => AppColors.actionPrimary,
                            'izin' => AppColors.warning,
                            'tiket' => AppColors.info,
                            'paket' => AppColors.tealStatus,
                            'pembayaran' => AppColors.success,
                            _ => AppColors.danger,
                          };
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              if (n.isUnread) {
                                ref.read(notificationsProvider.notifier).markRead(n.id);
                              }
                              Navigator.pop(ctx);
                              onTapNotification?.call(n);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: n.isUnread ? AppColors.bgSelected : AppColors.bgSubtle,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: n.isUnread
                                      ? AppColors.actionPrimary.withValues(alpha: 0.35)
                                      : AppColors.borderDefault,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Icon(icon, size: 18, color: accent),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                n.judul,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: n.isUnread ? FontWeight.w700 : FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                            if (n.isUnread)
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: const BoxDecoration(
                                                  color: AppColors.actionPrimary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          n.pesan,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textSecondary,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          '${n.namaPengirim != null ? "Dari ${n.namaPengirim} · " : ""}${formatDateTime(n.createdAt)}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Dialog for Admin/Superadmin to send direct instructions to any Technician or Customer.
Future<void> showSendInstructionDialog(BuildContext context, WidgetRef ref) async {
  List<RecipientUserModel> recipients = [];
  try {
    final res = await ref.read(dioProvider).get('/users/recipients');
    recipients = (res.data['data'] as List? ?? [])
        .map((e) => RecipientUserModel.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppColors.danger, content: Text(extractApiError(e))),
      );
    }
    return;
  }

  if (recipients.isEmpty || !context.mounted) return;

  String roleFilter = 'teknisi';
  int selectedUserId = recipients.firstWhere(
    (u) => u.role == 'teknisi',
    orElse: () => recipients.first,
  ).id;
  String tipe = 'instruksi';
  String routeTujuan = 'absensi';
  final judulCtrl = TextEditingController(text: 'Instruksi Admin: Cek Absensi Hari Ini');
  final pesanCtrl = TextEditingController(
    text: 'Mohon segera lakukan absensi masuk / cek status verifikasi absensi Anda hari ini.',
  );
  bool sending = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        final filtered = recipients.where((u) => u.role == roleFilter).toList();
        if (!filtered.any((u) => u.id == selectedUserId) && filtered.isNotEmpty) {
          selectedUserId = filtered.first.id;
        }

        void applyPreset(String label, String t, String route, String title, String msg) {
          setDlg(() {
            tipe = t;
            routeTujuan = route;
            judulCtrl.text = title;
            pesanCtrl.text = msg;
          });
        }

        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WayconetDialogHeader(
                    title: 'Kirim Instruksi / Pengingat',
                    subtitle: 'Masuk real-time ke lonceng notifikasi Teknisi atau Pelanggan',
                    icon: LucideIcons.megaphone,
                    onClose: sending ? null : () => Navigator.pop(ctx),
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'teknisi', label: Text('Ke Teknisi'), icon: Icon(LucideIcons.wrench, size: 15)),
                      ButtonSegment(value: 'pelanggan', label: Text('Ke Pelanggan'), icon: Icon(LucideIcons.users, size: 15)),
                    ],
                    selected: {roleFilter},
                    onSelectionChanged: (set) {
                      setDlg(() {
                        roleFilter = set.first;
                        final list = recipients.where((u) => u.role == roleFilter).toList();
                        if (list.isNotEmpty) selectedUserId = list.first.id;
                        if (roleFilter == 'pelanggan') {
                          tipe = 'pembayaran';
                          routeTujuan = 'tagihan';
                          judulCtrl.text = 'Pengingat Tagihan & Layanan Wayconet';
                          pesanCtrl.text = 'Halo, silakan cek tagihan atau status tiket Anda di aplikasi pelanggan Wayconet.';
                        } else {
                          tipe = 'instruksi';
                          routeTujuan = 'absensi';
                          judulCtrl.text = 'Instruksi Admin: Cek Absensi Hari Ini';
                          pesanCtrl.text = 'Mohon segera lakukan absensi masuk / cek status verifikasi absensi Anda hari ini.';
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: selectedUserId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Pilih Penerima'),
                    items: filtered
                        .map((u) => DropdownMenuItem(
                              value: u.id,
                              child: Text('${u.nama} (${u.subtitle})', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => selectedUserId = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text('Template Instruksi Cepat:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: roleFilter == 'teknisi'
                        ? [
                            ActionChip(
                              label: const Text('Cek Absen Masuk', style: TextStyle(fontSize: 11.5)),
                              onPressed: () => applyPreset(
                                'absen',
                                'absensi',
                                'absensi',
                                'Instruksi Admin: Segera Cek Absen',
                                'Mohon segera lakukan absen masuk/keluar beserta foto selfie GPS di wilayah tugas Anda.',
                              ),
                            ),
                            ActionChip(
                              label: const Text('Cek Pengajuan Izin', style: TextStyle(fontSize: 11.5)),
                              onPressed: () => applyPreset(
                                'izin',
                                'izin',
                                'izin',
                                'Instruksi Admin: Cek Status Izin',
                                'Mohon cek status pengajuan izin/sakit Anda dan lengkapi lampiran surat jika diperlukan.',
                              ),
                            ),
                            ActionChip(
                              label: const Text('Kerjakan Tiket', style: TextStyle(fontSize: 11.5)),
                              onPressed: () => applyPreset(
                                'tiket',
                                'tiket',
                                'tiket',
                                'Instruksi Admin: Segera Tangani Tiket',
                                'Ada tiket penugasan prioritas untuk Anda. Mohon segera klik Mulai Kerjakan dan unggah bukti selesai.',
                              ),
                            ),
                          ]
                        : [
                            ActionChip(
                              label: const Text('Ingatkan Tagihan', style: TextStyle(fontSize: 11.5)),
                              onPressed: () => applyPreset(
                                'bayar',
                                'pembayaran',
                                'tagihan',
                                'Pengingat Pembayaran Tagihan',
                                'Tagihan internet Wayconet Anda belum terbayar. Silakan lakukan pembayaran melalui menu Tagihan & Bayar.',
                              ),
                            ),
                            ActionChip(
                              label: const Text('Info Promo Paket', style: TextStyle(fontSize: 11.5)),
                              onPressed: () => applyPreset(
                                'paket',
                                'paket',
                                'paket',
                                'Upgrade Paket Internet Lebih Cepat',
                                'Anda dapat mengajukan upgrade ke paket Home 50 Mbps atau Bisnis 100 Mbps langsung dari menu Paket Internet.',
                              ),
                            ),
                          ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: judulCtrl,
                    decoration: const InputDecoration(labelText: 'Judul Instruksi'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pesanCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Isi Pesan / Instruksi'),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: sending ? null : () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: sending
                            ? null
                            : () async {
                                setDlg(() => sending = true);
                                try {
                                  final res = await ref.read(dioProvider).post(
                                    '/notifications/instruct',
                                    data: {
                                      'id_user_tujuan': selectedUserId,
                                      'tipe': tipe,
                                      'judul': judulCtrl.text.trim(),
                                      'pesan': pesanCtrl.text.trim(),
                                      'route_tujuan': routeTujuan,
                                    },
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppColors.success,
                                        content: Text(
                                          res.data['message']?.toString() ?? 'Instruksi terkirim!',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setDlg(() => sending = false);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppColors.danger,
                                        content: Text(extractApiError(e)),
                                      ),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(LucideIcons.send, size: 15),
                        label: Text(sending ? 'Mengirim...' : 'Kirim Instruksi'),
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
