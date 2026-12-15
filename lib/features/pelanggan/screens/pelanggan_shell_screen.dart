import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../notifications/widgets/notification_widgets.dart';
import 'pelanggan_billing_tab.dart';
import 'pelanggan_dashboard_tab.dart';
import 'pelanggan_home_tab.dart';
import 'pelanggan_package_tab.dart';

class PelangganShellScreen extends ConsumerStatefulWidget {
  const PelangganShellScreen({super.key});

  @override
  ConsumerState<PelangganShellScreen> createState() =>
      _PelangganShellScreenState();
}

class _PelangganShellScreenState extends ConsumerState<PelangganShellScreen> {
  int _selectedIndex = 0;

  void _selectTab(int idx) {
    if (_selectedIndex == idx) return;
    setState(() => _selectedIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    final pages = [
      PelangganDashboardTab(onNavigateTab: _selectTab),
      const PelangganHomeTab(),
      const PelangganPackageTab(),
      const PelangganBillingTab(),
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
                    user?.nama ?? 'Wayconet Pelanggan',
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
                    '${user?.pelanggan?.paket?.namaPaket ?? "Pelanggan"} · ${user?.pelanggan?.wilayah?.namaWilayah ?? "Wayconet"}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w400,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (user?.pelanggan != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: StatusBadge(label: user!.pelanggan!.statusLangganan),
            ),
          NotificationBellButton(
            onTapNotification: (n) {
              if (n.tipe == 'tiket' || n.routeTujuan == 'tiket') {
                _selectTab(1);
              } else if (n.tipe == 'paket' || n.routeTujuan == 'paket') {
                _selectTab(2);
              } else if (n.tipe == 'pembayaran' || n.routeTujuan == 'tagihan') {
                _selectTab(3);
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
              ref.read(pelangganDataVersionProvider.notifier).state++;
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
              icon: Icon(LucideIcons.house, size: 19),
              selectedIcon: Icon(
                LucideIcons.house,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.headset, size: 19),
              selectedIcon: Icon(
                LucideIcons.headset,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Gangguan',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.router, size: 19),
              selectedIcon: Icon(
                LucideIcons.router,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Paket',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.receiptText, size: 19),
              selectedIcon: Icon(
                LucideIcons.receiptText,
                size: 19,
                color: AppColors.actionPrimary,
              ),
              label: 'Tagihan',
            ),
          ],
        ),
      ),
    );
  }
}
