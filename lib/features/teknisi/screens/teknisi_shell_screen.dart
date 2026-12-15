import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../notifications/widgets/notification_widgets.dart';
import 'teknisi_attendance_tab.dart';
import 'teknisi_dashboard_tab.dart';
import 'teknisi_leave_tab.dart';
import 'teknisi_tickets_tab.dart';

class TeknisiShellScreen extends ConsumerStatefulWidget {
  const TeknisiShellScreen({super.key});

  @override
  ConsumerState<TeknisiShellScreen> createState() => _TeknisiShellScreenState();
}

class _TeknisiShellScreenState extends ConsumerState<TeknisiShellScreen> {
  int _selectedIndex = 0;

  void _selectTab(int idx) {
    if (_selectedIndex == idx) return;
    setState(() => _selectedIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final duty = user?.teknisi?.statusDuty ?? 'off_duty';
    final kode = user?.teknisi?.kodeTeknisi ?? '';

    final pages = [
      TeknisiDashboardTab(onNavigateTab: _selectTab),
      const TeknisiAttendanceTab(),
      const TeknisiTicketsTab(),
      const TeknisiLeaveTab(),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: AppBar(
        backgroundColor: AppColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 62,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderDefault),
        ),
        title: Row(
          children: [
            const WayconetBrandLogo(size: 34),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user?.nama ?? 'Wayconet Teknisi',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.25,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${kode.isNotEmpty ? "$kode · " : ""}${user?.teknisi?.wilayahDefault?.namaWilayah ?? "Teknisi Lapangan"}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w400,
                      fontFeatures: AppTextStyles.tabularFeatures,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: StatusBadge(label: duty),
          ),
          NotificationBellButton(
            onTapNotification: (n) {
              if (n.tipe == 'tiket' || n.routeTujuan == 'tiket') {
                _selectTab(2);
              } else if (n.tipe == 'izin' || n.routeTujuan == 'izin') {
                _selectTab(3);
              } else if (n.tipe == 'absensi' || n.routeTujuan == 'absensi') {
                _selectTab(1);
              } else {
                _selectTab(0);
              }
            },
          ),
          IconButton(
            tooltip: 'Segarkan Data',
            icon: const Icon(
              LucideIcons.refreshCw,
              size: 18,
              color: AppColors.textSecondary,
            ),
            onPressed: () {
              ref.read(authProvider.notifier).refreshMe();
              ref.read(notificationsProvider.notifier).refresh();
              ref.read(teknisiDataVersionProvider.notifier).state++;
            },
          ),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(
              LucideIcons.logOut,
              size: 18,
              color: AppColors.textSecondary,
            ),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: IndexedStack(
            index: _selectedIndex,
            children: pages,
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.bgSurface,
          border: Border(top: BorderSide(color: AppColors.borderDefault)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(LucideIcons.layoutDashboard, size: 19),
              selectedIcon: Icon(
                LucideIcons.layoutDashboard,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.fingerprintPattern, size: 19),
              selectedIcon: Icon(
                LucideIcons.fingerprintPattern,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Absensi',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.ticket, size: 19),
              selectedIcon: Icon(
                LucideIcons.ticket,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Tiket',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.fileText, size: 19),
              selectedIcon: Icon(
                LucideIcons.fileText,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Izin / Sakit',
            ),
          ],
        ),
      ),
    );
  }
}
