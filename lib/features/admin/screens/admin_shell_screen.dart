import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/widgets/notification_widgets.dart';
import '../providers/admin_providers.dart';

class _NavItem {
  final String label;
  final IconData icon;
  final String route;
  final bool superadminOnly;
  final int Function(DashboardSummaryModel)? badgeBuilder;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.route,
    this.superadminOnly = false,
    this.badgeBuilder,
  });
}

class _NavGroup {
  final String title;
  final List<_NavItem> items;

  const _NavGroup({required this.title, required this.items});
}

class AdminShellScreen extends ConsumerStatefulWidget {
  final Widget child;
  final String currentLocation;

  const AdminShellScreen({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen> {
  final _searchCtrl = TextEditingController();

  static final List<_NavGroup> _navGroups = [
    _NavGroup(
      title: 'OPERASIONAL',
      items: [
        const _NavItem(
          label: 'Beranda',
          icon: LucideIcons.layoutDashboard,
          route: '/admin/dashboard',
        ),
        const _NavItem(
          label: 'Rekap Kehadiran',
          icon: LucideIcons.fingerprintPattern,
          route: '/admin/attendance',
        ),
        _NavItem(
          label: 'Verifikasi Lokasi',
          icon: LucideIcons.mapPin,
          route: '/admin/verification',
          badgeBuilder: (s) => s.menungguVerifikasi,
        ),
        const _NavItem(
          label: 'Shift & Jadwal',
          icon: LucideIcons.calendarDays,
          route: '/admin/schedules',
        ),
        _NavItem(
          label: 'Pengajuan Izin',
          icon: LucideIcons.fileText,
          route: '/admin/leaves',
          badgeBuilder: (s) => s.pengajuanIzinCount,
        ),
      ],
    ),
    _NavGroup(
      title: 'LAYANAN',
      items: [
        _NavItem(
          label: 'Tiket & Penugasan',
          icon: LucideIcons.ticket,
          route: '/admin/tickets',
          badgeBuilder: (s) => s.tiketBelumDitugaskan,
        ),
        _NavItem(
          label: 'Pengajuan Paket',
          icon: LucideIcons.router,
          route: '/admin/package-requests',
          badgeBuilder: (s) => s.pengajuanPaketCount,
        ),
      ],
    ),
    const _NavGroup(
      title: 'ANALITIK & LAPORAN',
      items: [
        _NavItem(
          label: 'Laporan Operasional',
          icon: LucideIcons.chartColumn,
          route: '/admin/operational',
        ),
        _NavItem(
          label: 'Laporan Keuangan',
          icon: LucideIcons.receiptText,
          route: '/admin/finance',
          superadminOnly: true,
        ),
        _NavItem(
          label: 'Analisis per Daerah',
          icon: LucideIcons.map,
          route: '/admin/regional',
          superadminOnly: true,
        ),
      ],
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _searchHintForLocation(String loc) {
    if (loc.startsWith('/admin/attendance')) {
      return 'Cari teknisi, pelanggan, atau wilayah...';
    }
    if (loc.startsWith('/admin/finance')) return 'Cari pelanggan atau paket...';
    return 'Cari teknisi atau pelanggan...';
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isSuperadmin = user?.isSuperadmin ?? false;
    final summaryAsync = ref.watch(adminSummaryProvider);
    final summary = summaryAsync.valueOrNull ?? const DashboardSummaryModel();
    final searchQuery = ref.watch(adminSearchQueryProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 960;

    String todayFormatted;
    try {
      todayFormatted =
          DateFormat('EEEE, d MMM yyyy', 'id_ID').format(DateTime.now());
    } catch (_) {
      todayFormatted = DateFormat('dd MMM yyyy').format(DateTime.now());
    }

    Widget buildSidebarContent({required bool closeDrawerOnTap}) {
      return Container(
        width: 244,
        color: AppColors.bgSurface,
        child: Column(
          children: [
            // Brand Header
            Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.borderSubtle),
                ),
              ),
              child: const Row(
                children: [
                  WayconetBrandLogo(size: 34),
                  SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Wayconet',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.35,
                          ),
                        ),
                        Text(
                          'Admin Dashboard',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textTertiary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Grouped Navigation
            Expanded(
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                children: _navGroups.asMap().entries.map((entry) {
                  final groupIdx = entry.key;
                  final group = entry.value;
                  return Padding(
                    padding: EdgeInsets.only(top: groupIdx == 0 ? 0 : 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                          child: Text(
                            group.title,
                            style: AppTextStyles.eyebrow,
                          ),
                        ),
                        ...group.items.map((item) {
                          final selected =
                              widget.currentLocation.startsWith(item.route);
                          final badgeCount = item.badgeBuilder != null
                              ? item.badgeBuilder!(summary)
                              : 0;
                          final locked = item.superadminOnly && !isSuperadmin;

                          return _SidebarNavTile(
                            item: item,
                            selected: selected,
                            locked: locked,
                            badgeCount: badgeCount,
                            onTap: () {
                              if (closeDrawerOnTap) Navigator.pop(context);
                              context.go(item.route);
                            },
                          );
                        }),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

            // Refined Profile Footer Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.borderSubtle),
                ),
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderDefault),
                ),
                child: Row(
                  children: [
                    InitialsAvatar(name: user?.nama ?? 'Admin', radius: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            user?.nama ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            user?.roleDisplay ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Keluar',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 30, minHeight: 30),
                      icon: const Icon(
                        LucideIcons.logOut,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => ref.read(authProvider.notifier).logout(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildNotificationButton() {
      final notifs = summary.notifications;
      return PopupMenuButton<String>(
        tooltip: 'Notifikasi & Tindakan',
        offset: const Offset(0, 44),
        surfaceTintColor: Colors.transparent,
        color: AppColors.bgSurface,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.borderDefault),
        ),
        onSelected: (route) => context.go(route),
        itemBuilder: (ctx) {
          if (notifs.isEmpty) {
            return const [
              PopupMenuItem<String>(
                enabled: false,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.circleCheck,
                      size: 16,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Semua tugas sudah tertangani.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ];
          }
          return notifs.map((n) {
            final iconData = switch (n.tipe) {
              'fake_gps' => LucideIcons.triangleAlert,
              'leave' => LucideIcons.fileText,
              'ticket' => LucideIcons.ticket,
              'paket' => LucideIcons.router,
              _ => LucideIcons.mapPin,
            };
            final iconColor = switch (n.tipe) {
              'fake_gps' => AppColors.danger,
              'leave' => AppColors.actionPrimary,
              'ticket' => AppColors.info,
              'paket' => AppColors.tealStatus,
              _ => AppColors.warning,
            };
            return PopupMenuItem<String>(
              value: n.route,
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(iconData, size: 15, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n.judul,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          n.subjudul,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList();
        },
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.borderDefault),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                LucideIcons.bell,
                size: 17,
                color: AppColors.textSecondary,
              ),
              if (notifs.isNotEmpty)
                Positioned(
                  top: 7,
                  right: 7,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppColors.dangerDot,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.bgSurface, width: 1.2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    Widget buildTopHeader({bool showMenuButton = false}) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: const BoxDecoration(
          color: AppColors.bgSurface,
          border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
        ),
        child: Row(
          children: [
            if (showMenuButton) ...[
              Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(LucideIcons.menu, size: 20),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
              const SizedBox(width: 6),
            ],
            // Global Search Bar
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 330),
                child: SizedBox(
                  height: 37,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) =>
                        ref.read(adminSearchQueryProvider.notifier).state = v,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: _searchHintForLocation(widget.currentLocation),
                      prefixIcon: const Icon(
                        LucideIcons.search,
                        size: 16,
                        color: AppColors.textTertiary,
                      ),
                      prefixIconConstraints: const BoxConstraints(minWidth: 38),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 15),
                              onPressed: () {
                                _searchCtrl.clear();
                                ref
                                    .read(adminSearchQueryProvider.notifier)
                                    .state = '';
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      fillColor: AppColors.bgSubtle,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide:
                            const BorderSide(color: AppColors.borderDefault),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide:
                            const BorderSide(color: AppColors.borderDefault),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
            // Real-time indicator pill + tabular timestamp
            if (screenWidth >= 680) ...[
              Tooltip(
                message: 'Klik untuk segarkan data real-time',
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  onTap: () =>
                      ref.read(adminSummaryProvider.notifier).refresh(),
                  child: const StatusBadge(
                    label: 'Real-time',
                    semanticKey: 'realtime',
                    pulse: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Diperbarui ${summary.serverTimeWib}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                  fontFeatures: AppTextStyles.tabularFeatures,
                ),
              ),
              Container(
                width: 1,
                height: 20,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: AppColors.borderDefault,
              ),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                minimumSize: const Size(0, 36),
                foregroundColor: AppColors.actionPrimary,
                side: BorderSide(
                  color: AppColors.actionPrimary.withValues(alpha: 0.28),
                ),
                backgroundColor: AppColors.actionPrimarySubtle.withValues(
                  alpha: 0.45,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: () => showSendInstructionDialog(context, ref),
              icon: const Icon(LucideIcons.megaphone, size: 15),
              label: Text(
                screenWidth >= 760 ? 'Kirim Instruksi' : 'Instruksi',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            buildNotificationButton(),
            if (screenWidth >= 820) ...[
              const SizedBox(width: 14),
              Text(
                todayFormatted,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                  fontFeatures: AppTextStyles.tabularFeatures,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.bgApp,
        body: Row(
          children: [
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  right: BorderSide(color: AppColors.borderDefault),
                ),
              ),
              child: buildSidebarContent(closeDrawerOnTap: false),
            ),
            Expanded(
              child: Column(
                children: [
                  buildTopHeader(showMenuButton: false),
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      drawer: Drawer(
        backgroundColor: AppColors.bgSurface,
        child: SafeArea(child: buildSidebarContent(closeDrawerOnTap: true)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            buildTopHeader(showMenuButton: true),
            Expanded(child: widget.child),
          ],
        ),
      ),
    );
  }
}

class _SidebarNavTile extends StatefulWidget {
  final _NavItem item;
  final bool selected;
  final bool locked;
  final int badgeCount;
  final VoidCallback onTap;

  const _SidebarNavTile({
    required this.item,
    required this.selected,
    required this.locked,
    required this.badgeCount,
    required this.onTap,
  });

  @override
  State<_SidebarNavTile> createState() => _SidebarNavTileState();
}

class _SidebarNavTileState extends State<_SidebarNavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final locked = widget.locked;

    final bgColor = selected
        ? AppColors.bgSelected
        : (_hovered ? AppColors.bgSubtle : Colors.transparent);

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.standard,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? AppColors.actionPrimary.withValues(alpha: 0.16)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: AppMotion.fast,
                  width: 3,
                  height: selected ? 16 : 0,
                  margin: EdgeInsets.only(right: selected ? 8 : 0),
                  decoration: BoxDecoration(
                    color: AppColors.actionPrimary,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                Icon(
                  widget.item.icon,
                  size: 16.5,
                  color: selected
                      ? AppColors.actionPrimary
                      : (locked
                          ? AppColors.textDisabled
                          : (_hovered
                              ? AppColors.textPrimary
                              : AppColors.textSecondary)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.item.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: -0.1,
                      color: selected
                          ? AppColors.actionPrimaryText
                          : (locked
                              ? AppColors.textTertiary
                              : AppColors.textPrimary),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (locked)
                  const Icon(
                    LucideIcons.lock,
                    size: 13,
                    color: AppColors.textDisabled,
                  )
                else if (widget.badgeCount > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.actionPrimary
                          : AppColors.actionPrimarySubtle,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${widget.badgeCount}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? Colors.white : AppColors.actionPrimary,
                        fontFeatures: AppTextStyles.tabularFeatures,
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
}
