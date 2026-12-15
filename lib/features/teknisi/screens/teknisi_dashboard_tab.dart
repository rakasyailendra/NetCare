import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class TeknisiDashboardTab extends ConsumerStatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const TeknisiDashboardTab({
    super.key,
    required this.onNavigateTab,
  });

  @override
  ConsumerState<TeknisiDashboardTab> createState() => _TeknisiDashboardTabState();
}

class _TeknisiDashboardTabState extends ConsumerState<TeknisiDashboardTab> {
  bool _loading = true;
  String? _error;
  DateTime? _lastUpdated;
  Timer? _polling;

  List<AttendanceModel> _attendances = [];
  List<ScheduleModel> _schedules = [];
  List<TicketModel> _tickets = [];
  List<LeaveRequestModel> _leaves = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _polling = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _loadDashboard(silent: true);
    });
  }

  @override
  void dispose() {
    _polling?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboard({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final dio = ref.read(dioProvider);
      final results = await Future.wait([
        dio.get('/attendance'),
        dio.get('/schedules'),
        dio.get('/tickets'),
        dio.get('/leave-requests'),
      ]);

      final attendances = (results[0].data['data'] as List? ?? [])
          .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final schedules = (results[1].data['data'] as List? ?? [])
          .map((e) => ScheduleModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final tickets = (results[2].data['data'] as List? ?? [])
          .map((e) => TicketModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final leaves = (results[3].data['data'] as List? ?? [])
          .map((e) => LeaveRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();

      if (mounted) {
        setState(() {
          _attendances = attendances;
          _schedules = schedules;
          _tickets = tickets;
          _leaves = leaves;
          _lastUpdated = DateTime.now();
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _error = extractApiError(e);
        });
      }
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  String _dayShortId(DateTime dt) {
    const names = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return names[(dt.weekday - 1).clamp(0, 6)];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(teknisiDataVersionProvider, (prev, next) {
      if (prev != null && prev != next && mounted) {
        _loadDashboard(silent: true);
      }
    });

    final user = ref.watch(authProvider).user;
    final teknisi = user?.teknisi;
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final monthPrefix = DateFormat('yyyy-MM').format(now);

    AttendanceModel? todayAtt;
    for (final a in _attendances) {
      if (a.tanggal.startsWith(todayStr)) {
        todayAtt = a;
        break;
      }
    }

    ScheduleModel? todaySched;
    for (final s in _schedules) {
      if (s.tanggal.startsWith(todayStr)) {
        todaySched = s;
        break;
      }
    }

    // Monthly attendance statistics
    final monthAtts = _attendances.where((a) => a.tanggal.startsWith(monthPrefix)).toList();
    final hadirCount = monthAtts.where((a) => a.statusKehadiran == 'hadir').length;
    final izinCount = monthAtts.where((a) => a.statusKehadiran == 'izin').length;
    final sakitCount = monthAtts.where((a) => a.statusKehadiran == 'sakit').length;
    final alphaCount = monthAtts.where((a) => a.statusKehadiran == 'alpha').length;
    final terlambatCount = monthAtts.where((a) => a.terlambatMenit > 0).length;
    final totalMonthAtt = monthAtts.length;
    final hadirPct = totalMonthAtt > 0 ? ((hadirCount / totalMonthAtt) * 100).round() : 0;

    // Tickets breakdown
    final assignedTickets = _tickets.where((t) => t.status == 'ditugaskan').toList();
    final workingTickets = _tickets.where((t) => t.status == 'dikerjakan').toList();
    final completedTickets = _tickets.where((t) => t.status == 'selesai').toList();
    final activeTickets = [...workingTickets, ...assignedTickets];
    activeTickets.sort((a, b) {
      int score(TicketModel t) {
        var s = 0;
        if (t.status == 'dikerjakan') s += 100;
        if (t.slaBreached) s += 50;
        if (t.prioritas == 'tinggi') s += 20;
        if (t.prioritas == 'sedang') s += 10;
        return s;
      }

      return score(b).compareTo(score(a));
    });
    final urgentActiveCount =
        activeTickets.where((t) => t.prioritas == 'tinggi' || t.slaBreached).length;

    // Average response time for tickets that have responseTimeMenit
    final respValues = _tickets
        .where((t) => t.responseTimeMenit != null)
        .map((t) => t.responseTimeMenit!)
        .toList();
    final avgResp = respValues.isNotEmpty
        ? (respValues.reduce((a, b) => a + b) / respValues.length).round()
        : null;

    // Leave quota & pending
    final kuotaTotal = teknisi?.kuotaIzinTahunan ?? 12;
    final usedLeaveDays = _leaves
        .where((l) => l.status == 'disetujui')
        .fold<int>(0, (sum, l) => sum + l.durasiHari);
    final remainingQuota = (kuotaTotal - usedLeaveDays).clamp(0, kuotaTotal);
    final pendingLeaves = _leaves.where((l) => l.status == 'menunggu').length;

    // Today attendance state flags
    final isRejectedToday = todayAtt?.statusVerifikasi == 'ditolak';
    final hasCheckedIn = todayAtt?.jamMasuk != null && !isRejectedToday;
    final hasCheckedOut = todayAtt?.jamKeluar != null;
    final duty = teknisi?.statusDuty ?? 'off_duty';
    final wilayahAktif = todaySched?.wilayah?.namaWilayah ??
        todayAtt?.wilayahTugas?.namaWilayah ??
        teknisi?.wilayahDefault?.namaWilayah ??
        'Surabaya Timur';

    // Build 7-day rolling schedule starting today
    final next7Days = List.generate(7, (i) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      final key = DateFormat('yyyy-MM-dd').format(d);
      ScheduleModel? matched;
      for (final s in _schedules) {
        if (s.tanggal.startsWith(key)) {
          matched = s;
          break;
        }
      }
      return (date: d, key: key, schedule: matched, isToday: i == 0);
    });

    // Build last 7 days attendance strip
    final last7Days = List.generate(7, (i) {
      final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: 6 - i));
      final key = DateFormat('yyyy-MM-dd').format(d);
      AttendanceModel? matched;
      for (final a in _attendances) {
        if (a.tanggal.startsWith(key)) {
          matched = a;
          break;
        }
      }
      return (date: d, attendance: matched, isToday: i == 6);
    });

    final updatedText = _lastUpdated != null
        ? 'Live · ${DateFormat('HH:mm').format(_lastUpdated!)} WIB'
        : 'Memuat...';

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.read(authProvider.notifier).refreshMe(),
          _loadDashboard(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. DARK PETROL-TEAL MONITORING HERO CARD
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.brandHero,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
              ),
              boxShadow: AppShadows.floating,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: duty == 'on_duty'
                                    ? const Color(0xFF4ADE80)
                                    : const Color(0xFFFBBF24),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                updatedText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(label: duty),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${_greeting()}, ${user?.firstName ?? "Teknisi"}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${teknisi?.kodeTeknisi ?? "Teknisi"} · Wilayah $wilayahAktif · ${formatDateId(now.toIso8601String(), withDayName: true)}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),

                // Operational Today Telemetry Box inside Hero
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.clock,
                            size: 14,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              todaySched?.shift != null
                                  ? '${todaySched!.shift!.namaShift} (${todaySched.shift!.jamMulaiShort}–${todaySched.shift!.jamSelesaiShort} WIB)'
                                  : 'Tidak ada jadwal shift khusus hari ini',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (todayAtt != null)
                            StatusBadge(label: todayAtt.statusVerifikasi, fontSize: 10.5),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroTelemetryCell(
                              label: 'Absen Masuk',
                              value: todayAtt?.jamMasuk != null
                                  ? formatTimeOnly(todayAtt!.jamMasuk, withWib: true)
                                  : 'Belum absen',
                              highlight: hasCheckedIn,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 28,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: _HeroTelemetryCell(
                                label: 'Absen Keluar',
                                value: todayAtt?.jamKeluar != null
                                    ? formatTimeOnly(todayAtt!.jamKeluar, withWib: true)
                                    : 'Belum pulang',
                                highlight: hasCheckedOut,
                              ),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 28,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: _HeroTelemetryCell(
                                label: 'Jarak GPS',
                                value: todayAtt?.jarakMasukMeter != null
                                    ? formatDistance(todayAtt!.jarakMasukMeter)
                                    : '—',
                                highlight: todayAtt?.dalamRadius == true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Primary Hero CTA Row
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brandHero,
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => widget.onNavigateTab(1),
                        icon: Icon(
                          hasCheckedOut
                              ? LucideIcons.squareCheck
                              : (hasCheckedIn ? LucideIcons.logOut : LucideIcons.fingerprintPattern),
                          size: 16,
                        ),
                        label: Text(
                          isRejectedToday
                              ? 'Absen Ulang Masuk'
                              : (hasCheckedOut
                                  ? 'Rekap Absensi'
                                  : (hasCheckedIn ? 'Absen Keluar' : 'Absen Masuk')),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => widget.onNavigateTab(2),
                        icon: const Icon(LucideIcons.ticket, size: 16),
                        label: Text(
                          'Tiket Aktif (${activeTickets.length})',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            WayconetCard(
              color: AppColors.dangerBg,
              borderColor: AppColors.danger.withValues(alpha: 0.3),
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(LucideIcons.circleAlert, color: AppColors.danger, size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger)),
                  ),
                  TextButton(onPressed: _loadDashboard, child: const Text('Coba Lagi')),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // 2. ATTENTION / ALERT NOTICES (if any)
          if (isRejectedToday) ...[
            _ActionAlertBanner(
              icon: LucideIcons.triangleAlert,
              accent: AppColors.danger,
              bg: AppColors.dangerBg,
              title: 'Absensi masuk hari ini ditolak Admin',
              subtitle: todayAtt?.alasanPenolakan ?? 'Mohon lakukan absensi ulang sesuai titik wilayah.',
              actionLabel: 'Absen Ulang',
              onTap: () => widget.onNavigateTab(1),
            ),
            const SizedBox(height: 10),
          ] else if (todayAtt != null && todayAtt.statusVerifikasi == 'menunggu') ...[
            _ActionAlertBanner(
              icon: LucideIcons.clock,
              accent: AppColors.warning,
              bg: AppColors.warningBg,
              title: 'Bukti absensi menunggu verifikasi',
              subtitle: 'Foto & koordinat masuk tercatat ${formatTimeOnly(todayAtt.jamMasuk, withWib: true)}.',
              actionLabel: 'Lihat',
              onTap: () => widget.onNavigateTab(1),
            ),
            const SizedBox(height: 10),
          ],
          if (pendingLeaves > 0) ...[
            _ActionAlertBanner(
              icon: LucideIcons.fileText,
              accent: AppColors.info,
              bg: AppColors.infoBg,
              title: '$pendingLeaves pengajuan izin/sakit sedang ditinjau',
              subtitle: 'Pantau keputusan Admin Operasional di menu Izin / Sakit.',
              actionLabel: 'Buka',
              onTap: () => widget.onNavigateTab(3),
            ),
            const SizedBox(height: 10),
          ],

          // 3. 2x2 MONITORING KPI CARDS
          if (_loading)
            const WayconetSkeletonGrid(count: 2)
          else ...[
            Row(
              children: [
                Expanded(
                  child: _InteractiveKpiCard(
                    title: 'Kehadiran Bulan Ini',
                    value: '$hadirPct%',
                    subtitle: '$hadirCount dari $totalMonthAtt hari tercatat',
                    icon: LucideIcons.shieldCheck,
                    accent: AppColors.success,
                    progress: totalMonthAtt > 0 ? hadirCount / totalMonthAtt : 0,
                    onTap: () => widget.onNavigateTab(1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _InteractiveKpiCard(
                    title: 'Tiket Tugas Aktif',
                    value: '${activeTickets.length}',
                    subtitle: urgentActiveCount > 0
                        ? '$urgentActiveCount prioritas tinggi / SLA'
                        : '${workingTickets.length} dikerjakan · ${assignedTickets.length} baru',
                    subtitleColor: urgentActiveCount > 0 ? AppColors.danger : AppColors.textTertiary,
                    icon: LucideIcons.wrench,
                    accent: urgentActiveCount > 0 ? AppColors.danger : AppColors.warning,
                    onTap: () => widget.onNavigateTab(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _InteractiveKpiCard(
                    title: 'Tiket Selesai',
                    value: '${completedTickets.length}',
                    subtitle: avgResp != null
                        ? 'Rata-rata respons $avgResp mnt'
                        : 'Dari ${_tickets.length} total penugasan',
                    icon: LucideIcons.circleCheck,
                    accent: AppColors.actionPrimary,
                    onTap: () => widget.onNavigateTab(2),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _InteractiveKpiCard(
                    title: 'Sisa Kuota Izin',
                    value: '$remainingQuota',
                    valueSuffix: '/ $kuotaTotal hr',
                    subtitle: pendingLeaves > 0
                        ? '$pendingLeaves menunggu persetujuan'
                        : 'Terpakai $usedLeaveDays hari tahun ini',
                    icon: LucideIcons.calendarCheck,
                    accent: AppColors.tealStatus,
                    progress: kuotaTotal > 0 ? remainingQuota / kuotaTotal : 0,
                    onTap: () => widget.onNavigateTab(3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 4. MONITORING KEHADIRAN BULAN INI (Figma Admin Stacked Bar style + 7-Day Activity Strip)
            WayconetCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Monitoring Kehadiran Bulan Ini',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Rekap status absensi & kedisiplinan 7 hari terakhir',
                              style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                            ),
                          ],
                        ),
                      ),
                      if (terlambatCount > 0)
                        StatusBadge(
                          label: '$terlambatCount terlambat',
                          semanticKey: 'terlambat',
                        )
                      else
                        const StatusBadge(label: 'Tepat waktu', semanticKey: 'hadir'),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Stacked Proportion Bar
                  _StackedStatusBar(
                    segments: [
                      (count: hadirCount, color: AppColors.successDot),
                      (count: izinCount, color: AppColors.tealStatus),
                      (count: sakitCount, color: AppColors.infoDot),
                      (count: alphaCount, color: AppColors.dangerDot),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _LegendCount(label: 'Hadir', count: hadirCount, color: AppColors.successDot)),
                      Expanded(child: _LegendCount(label: 'Izin', count: izinCount, color: AppColors.tealStatus)),
                      Expanded(child: _LegendCount(label: 'Sakit', count: sakitCount, color: AppColors.infoDot)),
                      Expanded(child: _LegendCount(label: 'Alpha', count: alphaCount, color: AppColors.dangerDot)),
                    ],
                  ),
                  const Divider(height: 22),

                  // 7-Day Streak Row
                  const Text(
                    'Aktivitas 7 Hari Terakhir',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: last7Days.map((item) {
                      final status = item.attendance?.statusKehadiran;
                      Color dotBg;
                      IconData icon;
                      Color iconColor;
                      if (status == 'hadir') {
                        dotBg = AppColors.successBg;
                        icon = LucideIcons.check;
                        iconColor = AppColors.success;
                      } else if (status == 'izin') {
                        dotBg = AppColors.tealStatusBg;
                        icon = LucideIcons.calendarClock;
                        iconColor = AppColors.tealStatus;
                      } else if (status == 'sakit') {
                        dotBg = AppColors.infoBg;
                        icon = LucideIcons.activity;
                        iconColor = AppColors.info;
                      } else if (status == 'alpha') {
                        dotBg = AppColors.dangerBg;
                        icon = LucideIcons.x;
                        iconColor = AppColors.danger;
                      } else {
                        dotBg = AppColors.bgMuted;
                        icon = LucideIcons.clock;
                        iconColor = AppColors.textDisabled;
                      }
                      return Column(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: dotBg,
                              shape: BoxShape.circle,
                              border: item.isToday
                                  ? Border.all(color: AppColors.actionPrimary, width: 2)
                                  : null,
                            ),
                            child: Icon(icon, size: 17, color: iconColor),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _dayShortId(item.date),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: item.isToday ? FontWeight.w700 : FontWeight.w500,
                              color: item.isToday ? AppColors.actionPrimary : AppColors.textTertiary,
                            ),
                          ),
                          Text(
                            '${item.date.day}',
                            style: const TextStyle(fontSize: 10, color: AppColors.textDisabled),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 5. JADWAL SHIFT 7 HARI KE DEPAN
            WayconetCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Jadwal Shift 7 Hari Ke Depan',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigateTab(1),
                        child: const Text('Lihat Semua'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 102,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: next7Days.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final d = next7Days[idx];
                        final sched = d.schedule;
                        final isPagi = sched?.shift?.namaShift.toLowerCase().contains('pagi') ?? false;
                        final isSiang = sched?.shift?.namaShift.toLowerCase().contains('siang') ?? false;
                        final accent = sched == null
                            ? AppColors.borderStrong
                            : (isSiang ? AppColors.warningDot : AppColors.actionPrimary);
                        return Container(
                          width: 114,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: d.isToday ? AppColors.bgSelected : AppColors.bgSubtle,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: d.isToday ? AppColors.actionPrimary : AppColors.borderDefault,
                              width: d.isToday ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${_dayShortId(d.date)}, ${d.date.day}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: d.isToday ? AppColors.actionPrimary : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (d.isToday) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(
                                        color: AppColors.actionPrimary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: sched == null
                                      ? AppColors.bgMuted
                                      : accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  sched?.shift?.shortLabel ?? 'Libur',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: sched == null
                                        ? AppColors.textTertiary
                                        : (isPagi ? AppColors.actionPrimary : accent),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                sched?.shift != null
                                    ? '${sched!.shift!.jamMulaiShort}–${sched.shift!.jamSelesaiShort}'
                                    : 'Off shift',
                                style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                sched?.wilayah?.namaWilayah ?? '—',
                                style: const TextStyle(fontSize: 10, color: AppColors.textTertiary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 6. ANTREAN TUGAS PRIORITAS
            WayconetCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tugas Prioritas & Berjalan',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tiket aktif yang perlu segera Anda kerjakan atau selesaikan',
                              style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigateTab(2),
                        child: const Text('Buka Tiket →'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (activeTickets.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.bgSubtle,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(LucideIcons.circleCheck, color: AppColors.success, size: 19),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tidak ada tiket tertunda saat ini. Semua tugas telah ditangani!',
                              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...activeTickets.take(3).map(
                          (t) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => widget.onNavigateTab(2),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: t.status == 'dikerjakan'
                                      ? AppColors.bgSelected
                                      : AppColors.bgSubtle,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: t.slaBreached
                                        ? AppColors.danger.withValues(alpha: 0.4)
                                        : AppColors.borderDefault,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          t.nomorTiket,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textTertiary,
                                          ),
                                        ),
                                        const Spacer(),
                                        StatusBadge(label: t.prioritas, fontSize: 10.5),
                                        const SizedBox(width: 6),
                                        StatusBadge(label: t.status, fontSize: 10.5),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      t.judul,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(LucideIcons.mapPin,
                                            size: 13, color: AppColors.textTertiary),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            '${t.namaPelanggan} · ${t.wilayahPelanggan}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          'SLA ${t.slaTargetMenit} mnt',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: t.slaBreached
                                                ? AppColors.danger
                                                : AppColors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 7. QUICK NAVIGATION SHORTCUTS
            Row(
              children: [
                Expanded(
                  child: _QuickTileButton(
                    icon: LucideIcons.crosshair,
                    label: 'Absen GPS',
                    color: AppColors.actionPrimary,
                    onTap: () => widget.onNavigateTab(1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickTileButton(
                    icon: LucideIcons.wrench,
                    label: 'Kerjakan Tiket',
                    color: AppColors.warning,
                    onTap: () => widget.onNavigateTab(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickTileButton(
                    icon: LucideIcons.fileText,
                    label: 'Izin / Sakit',
                    color: AppColors.info,
                    onTap: () => widget.onNavigateTab(3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _HeroTelemetryCell extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _HeroTelemetryCell({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.72)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: highlight ? const Color(0xFF86EFAC) : Colors.white,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _InteractiveKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String? valueSuffix;
  final String subtitle;
  final Color? subtitleColor;
  final IconData icon;
  final Color accent;
  final double? progress;
  final VoidCallback onTap;

  const _InteractiveKpiCard({
    required this.title,
    required this.value,
    this.valueSuffix,
    required this.subtitle,
    this.subtitleColor,
    required this.icon,
    required this.accent,
    this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WayconetCard(
      padding: const EdgeInsets.all(14),
      interactive: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: AppTextStyles.kpiValue.copyWith(fontSize: 22),
              ),
                if (valueSuffix != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    valueSuffix!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: subtitleColor ?? AppColors.textTertiary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: progress!.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: AppColors.bgMuted,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ],
        ),
      );
  }
}

class _StackedStatusBar extends StatelessWidget {
  final List<({int count, Color color})> segments;

  const _StackedStatusBar({required this.segments});

  @override
  Widget build(BuildContext context) {
    final total = segments.fold<int>(0, (s, e) => s + e.count);
    if (total == 0) {
      return Container(
        height: 10,
        decoration: BoxDecoration(
          color: AppColors.bgMuted,
          borderRadius: BorderRadius.circular(6),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: Row(
          children: segments
              .where((s) => s.count > 0)
              .map(
                (s) => Expanded(
                  flex: s.count,
                  child: Container(
                    margin: const EdgeInsets.only(right: 1.5),
                    color: s.color,
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _LegendCount extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _LegendCount({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            '$label ($count)',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ActionAlertBanner extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final Color bg;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  const _ActionAlertBanner({
    required this.icon,
    required this.accent,
    required this.bg,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$actionLabel →',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickTileButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickTileButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WayconetCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      interactive: true,
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
