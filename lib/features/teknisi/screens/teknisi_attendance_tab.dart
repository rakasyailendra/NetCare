import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/models.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/tab_sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../../auth/providers/auth_provider.dart';

class TeknisiAttendanceTab extends ConsumerStatefulWidget {
  const TeknisiAttendanceTab({super.key});

  @override
  ConsumerState<TeknisiAttendanceTab> createState() => _TeknisiAttendanceTabState();
}

class _TeknisiAttendanceTabState extends ConsumerState<TeknisiAttendanceTab> {
  final ImagePicker _picker = ImagePicker();
  bool _loading = true;
  bool _submitting = false;
  bool _locating = false;
  String? _error;

  List<AttendanceModel> _history = [];
  List<ScheduleModel> _upcomingSchedules = [];
  AttendanceModel? _todayAttendance;
  ScheduleModel? _todaySchedule;
  Timer? _polling;

  double? _latitude;
  double? _longitude;
  double? _gpsAccuracy;
  bool _isMockLocation = false;
  String? _locationStatus;

  Uint8List? _selfieBytes;
  String? _selfieName;

  @override
  void initState() {
    super.initState();
    _loadAttendance();
    _polling = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted) _loadAttendance(silent: true);
    });
  }

  @override
  void dispose() {
    _polling?.cancel();
    super.dispose();
  }

  int _haversineMeters(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return (r * c).round();
  }

  Future<void> _loadAttendance({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final dio = ref.read(dioProvider);
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final results = await Future.wait([
        dio.get('/attendance'),
        dio.get('/schedules'),
      ]);

      final list = (results[0].data['data'] as List? ?? [])
          .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final allScheds = (results[1].data['data'] as List? ?? [])
          .map((e) => ScheduleModel.fromJson(e as Map<String, dynamic>))
          .toList();

      ScheduleModel? todaySched;
      for (final s in allScheds) {
        if (s.tanggal.startsWith(todayStr)) {
          todaySched = s;
          break;
        }
      }
      final upcoming = allScheds
          .where((s) => s.tanggal.compareTo(todayStr) >= 0)
          .toList()
        ..sort((a, b) => a.tanggal.compareTo(b.tanggal));

      AttendanceModel? today;
      for (final item in list) {
        if (item.tanggal.startsWith(todayStr)) {
          today = item;
          break;
        }
      }
      if (mounted) {
        setState(() {
          _history = list;
          _todayAttendance = today;
          _todaySchedule = todaySched;
          _upcomingSchedules = upcoming.take(5).toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = extractApiError(e);
          _loading = false;
        });
      }
    }
  }

  WilayahModel? _targetWilayah() {
    return _todaySchedule?.wilayah ??
        _todayAttendance?.wilayahTugas ??
        ref.read(authProvider).user?.teknisi?.wilayahDefault;
  }

  Future<void> _fetchGpsLocation() async {
    setState(() {
      _locating = true;
      _locationStatus = null;
    });
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationStatus = 'Layanan GPS tidak aktif. Aktifkan lokasi pada perangkat Anda.';
          _locating = false;
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _locationStatus = 'Izin akses lokasi ditolak oleh pengguna/browser.';
          _locating = false;
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best),
      );
      setState(() {
        _latitude = pos.latitude;
        _longitude = pos.longitude;
        _gpsAccuracy = pos.accuracy;
        _isMockLocation = pos.isMocked;
        _locationStatus = pos.isMocked
            ? 'PERINGATAN: Fake GPS / Mock Location terdeteksi! Absensi akan ditolak server.'
            : 'Koordinat GPS terkunci dengan akurasi ± ${pos.accuracy.toStringAsFixed(0)} m.';
        _locating = false;
      });
    } catch (e) {
      setState(() {
        _locationStatus = 'Gagal mengambil GPS perangkat: $e';
        _locating = false;
      });
    }
  }

  void _useDemoCoordinate({required bool insideRadius}) {
    final target = _targetWilayah();
    final baseLat = target?.latitude ?? -7.3384;
    final baseLng = target?.longitude ?? 112.7956;
    setState(() {
      _latitude = insideRadius ? baseLat + 0.0009 : baseLat + 0.0110;
      _longitude = insideRadius ? baseLng + 0.0008 : baseLng - 0.0050;
      _gpsAccuracy = insideRadius ? 8.5 : 15.0;
      _isMockLocation = false;
      _locationStatus = insideRadius
          ? 'Koordinat demo dalam radius wilayah ${target?.namaWilayah ?? "tugas"} (± 9 m).'
          : 'Koordinat demo di luar batas radius wilayah tugas (uji jarak).';
    });
  }

  Future<void> _pickSelfie(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1200,
        imageQuality: 82,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _selfieBytes = bytes;
        _selfieName = file.name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e')),
        );
      }
    }
  }

  void _useDemoSelfie() {
    // Valid 1x1 teal PNG bytes for fast end-to-end testing on Chrome without webcam
    const b64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    setState(() {
      _selfieBytes = base64Decode(b64);
      _selfieName = 'selfie_demo_${DateFormat('HHmmss').format(DateTime.now())}.png';
    });
  }

  String _deviceInfoString() {
    if (kIsWeb) return 'Chrome Web · v2.3.0';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android Mobile · v2.3.0',
      TargetPlatform.iOS => 'iOS Mobile · v2.3.0',
      TargetPlatform.windows => 'Windows Desktop · v2.3.0',
      _ => 'Wayconet Mobile · v2.3.0',
    };
  }

  Future<void> _submitAttendance(String tipe) async {
    if (_latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.warning,
          content: Text('Ambil titik koordinat GPS terlebih dahulu sebelum absensi.'),
        ),
      );
      return;
    }

    if (!_isMockLocation && _selfieBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.warning,
          content: Text('Unggah foto selfie absen $tipe terlebih dahulu untuk verifikasi admin.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final dio = ref.read(dioProvider);
      final map = <String, dynamic>{
        'latitude': _latitude,
        'longitude': _longitude,
        'akurasi_gps': _gpsAccuracy ?? 10.0,
        'info_perangkat': _deviceInfoString(),
        'is_mock_location': _isMockLocation ? 1 : 0,
        'tipe': tipe,
      };
      if (_selfieBytes != null) {
        map['foto'] = MultipartFile.fromBytes(
          _selfieBytes!,
          filename: _selfieName ?? 'selfie_$tipe.jpg',
        );
      }

      final res = await dio.post('/attendance', data: FormData.fromMap(map));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(res.data['message']?.toString() ?? 'Absensi $tipe berhasil!'),
          ),
        );
      }
      setState(() {
        _selfieBytes = null;
        _selfieName = null;
      });
      await ref.read(authProvider.notifier).refreshMe();
      ref.read(teknisiDataVersionProvider.notifier).state++;
      await _loadAttendance();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(extractApiError(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRejectedCheckIn = _todayAttendance?.statusVerifikasi == 'ditolak';
    final hasCheckedIn = _todayAttendance?.jamMasuk != null && !isRejectedCheckIn;
    final hasCheckedOut = _todayAttendance?.jamKeluar != null;
    final nextType = !hasCheckedIn ? 'masuk' : 'keluar';
    final targetWil = _targetWilayah();

    int? distanceMeters;
    bool? inRadius;
    if (_latitude != null && _longitude != null && targetWil != null) {
      distanceMeters = _haversineMeters(_latitude!, _longitude!, targetWil.latitude, targetWil.longitude);
      inRadius = distanceMeters <= targetWil.radiusMeter;
    }

    return RefreshIndicator(
      onRefresh: _loadAttendance,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Today's Status & Uploaded Photos Card
          WayconetCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.fingerprintPattern, color: AppColors.actionPrimary, size: 19),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Absensi Hari Ini',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          Text(
                            '${formatDateId(DateTime.now().toIso8601String(), withDayName: true)}${_todaySchedule?.shift != null ? " · ${_todaySchedule!.shift!.namaShift} (${_todaySchedule!.shift!.jamMulaiShort}–${_todaySchedule!.shift!.jamSelesaiShort})" : ""}',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                    if (_todayAttendance != null)
                      StatusBadge(label: _todayAttendance!.statusVerifikasi),
                  ],
                ),
                const SizedBox(height: 14),
                if (_loading)
                  const WayconetSkeletonList(itemCount: 2, itemHeight: 78)
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _AttendanceSlotTile(
                          title: 'Absen Masuk',
                          time: formatTimeOnly(_todayAttendance?.jamMasuk, withWib: true),
                          coord: _todayAttendance?.latMasuk != null
                              ? '${_todayAttendance!.latMasuk!.toStringAsFixed(4)}, ${_todayAttendance!.longMasuk!.toStringAsFixed(4)}'
                              : 'Belum dicatat',
                          accuracy: _todayAttendance?.akurasiGpsMasuk != null
                              ? '± ${_todayAttendance!.akurasiGpsMasuk!.toStringAsFixed(0)} m'
                              : null,
                          photoUrl: _todayAttendance?.fotoMasukUrl,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AttendanceSlotTile(
                          title: 'Absen Keluar',
                          time: formatTimeOnly(_todayAttendance?.jamKeluar, withWib: true),
                          coord: _todayAttendance?.latKeluar != null
                              ? '${_todayAttendance!.latKeluar!.toStringAsFixed(4)}, ${_todayAttendance!.longKeluar!.toStringAsFixed(4)}'
                              : 'Belum dicatat',
                          accuracy: _todayAttendance?.akurasiGpsKeluar != null
                              ? '± ${_todayAttendance!.akurasiGpsKeluar!.toStringAsFixed(0)} m'
                              : null,
                          photoUrl: _todayAttendance?.fotoKeluarUrl,
                        ),
                      ),
                    ],
                  ),
                  if (_todayAttendance?.alasanPenolakan != null &&
                      _todayAttendance!.alasanPenolakan!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Alasan Penolakan: ${_todayAttendance!.alasanPenolakan}',
                        style: const TextStyle(color: AppColors.danger, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Check-in / Check-out Capture Card (GPS Accuracy + Map + Selfie Foto Masuk / Keluar)
          if (!hasCheckedOut)
            WayconetCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hasCheckedIn ? 'Catat Absen Keluar' : 'Catat Absen Masuk',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Validasi koordinat GPS, akurasi, dan foto selfie $nextType (waktu dicatat server).',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (targetWil != null)
                        StatusBadge(
                          label: targetWil.namaWilayah,
                          semanticKey: 'izin',
                          showDot: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // GPS Telemetry Panel
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.bgSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _isMockLocation ? AppColors.danger : AppColors.borderDefault,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _isMockLocation ? LucideIcons.triangleAlert : LucideIcons.crosshair,
                              size: 16,
                              color: _isMockLocation ? AppColors.danger : AppColors.actionPrimary,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Titik Koordinat & Akurasi GPS',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (_latitude != null)
                              StatusBadge(
                                label: _isMockLocation
                                    ? 'Lokasi palsu'
                                    : (inRadius == false
                                        ? 'Di luar radius · ${formatDistance(distanceMeters)}'
                                        : 'Dalam radius · ${formatDistance(distanceMeters ?? 0)}'),
                                semanticKey: _isMockLocation
                                    ? 'lokasi_palsu'
                                    : (inRadius == false ? 'di_luar_radius' : 'dalam_radius'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _GpsMetricCell(
                                label: 'Koordinat',
                                value: _latitude != null
                                    ? '${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}'
                                    : 'Belum diambil',
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 100,
                              child: _GpsMetricCell(
                                label: 'Akurasi GPS',
                                value: _gpsAccuracy != null ? '± ${_gpsAccuracy!.toStringAsFixed(1)} m' : '—',
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 115,
                              child: _GpsMetricCell(
                                label: 'Batas Radius',
                                value: targetWil != null ? '${targetWil.radiusMeter} m' : '500 m',
                              ),
                            ),
                          ],
                        ),
                        if (_locationStatus != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _locationStatus!,
                            style: TextStyle(
                              fontSize: 12,
                              color: _isMockLocation ? AppColors.danger : AppColors.textSecondary,
                              fontWeight: _isMockLocation ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),

                        // Mini live map preview when coordinates captured
                        if (_latitude != null && _longitude != null) ...[
                          SizedBox(
                            height: 155,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: FlutterMap(
                                key: ValueKey('${_latitude}_$_longitude'),
                                options: MapOptions(
                                  initialCenter: LatLng(_latitude!, _longitude!),
                                  initialZoom: 15,
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName: 'id.wayconet.app',
                                  ),
                                  if (targetWil != null)
                                    CircleLayer(
                                      circles: [
                                        CircleMarker(
                                          point: LatLng(targetWil.latitude, targetWil.longitude),
                                          radius: targetWil.radiusMeter.toDouble(),
                                          useRadiusInMeter: true,
                                          color: AppColors.actionPrimary.withValues(alpha: 0.16),
                                          borderColor: AppColors.actionPrimary,
                                          borderStrokeWidth: 1.8,
                                        ),
                                      ],
                                    ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: LatLng(_latitude!, _longitude!),
                                        width: 32,
                                        height: 32,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: _isMockLocation ? AppColors.dangerDot : AppColors.successDot,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Colors.white, width: 2.5),
                                            boxShadow: AppShadows.cardHover,
                                          ),
                                          child: const Icon(
                                            LucideIcons.mapPin,
                                            color: Colors.white,
                                            size: 15,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],

                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _locating ? null : _fetchGpsLocation,
                              icon: _locating
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(LucideIcons.crosshair, size: 15),
                              label: const Text('Ambil GPS Perangkat'),
                            ),
                            TextButton.icon(
                              onPressed: () => _useDemoCoordinate(insideRadius: true),
                              icon: const Icon(LucideIcons.mapPin, size: 15),
                              label: const Text('GPS Demo (Dalam Radius)'),
                            ),
                            TextButton.icon(
                              onPressed: () => _useDemoCoordinate(insideRadius: false),
                              icon: const Icon(LucideIcons.triangleAlert, size: 15),
                              label: const Text('Demo Luar Radius'),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeThumbColor: AppColors.danger,
                          title: const Text(
                            'Simulasi Fake GPS (Uji KNF-01)',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Uji penolakan Mock Location (HTTP 422) dari server',
                            style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
                          ),
                          value: _isMockLocation,
                          onChanged: (val) {
                            setState(() {
                              _isMockLocation = val;
                              if (val && _latitude == null) {
                                _useDemoCoordinate(insideRadius: true);
                                _isMockLocation = true;
                              }
                              _locationStatus = val
                                  ? 'Mode Uji Fake GPS aktif — klik kirim untuk menguji penolakan 422 server.'
                                  : 'Mode Uji Fake GPS dimatikan.';
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Photo Masuk / Keluar Capture Frame with GPS Watermark Preview
                  Text(
                    'Foto Selfie Absen ${hasCheckedIn ? "Keluar" : "Masuk"} (Wajib)',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 185,
                      color: AppColors.bgInverse,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_selfieBytes != null)
                            Image.memory(_selfieBytes!, fit: BoxFit.cover)
                          else
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.camera,
                                    color: Colors.white.withValues(alpha: 0.45),
                                    size: 34,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Ambil atau unggah foto selfie $nextType',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                          Positioned(
                            left: 12,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())} WIB · ${nextType.toUpperCase()}',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10.5,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _latitude != null
                                        ? '${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)} · ± ${(_gpsAccuracy ?? 9).toStringAsFixed(0)} m'
                                        : 'Koordinat belum diambil',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10,
                                      color: Colors.white.withValues(alpha: 0.85),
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
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickSelfie(ImageSource.camera),
                        icon: const Icon(LucideIcons.camera, size: 15),
                        label: const Text('Ambil Kamera'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickSelfie(ImageSource.gallery),
                        icon: const Icon(LucideIcons.image, size: 15),
                        label: const Text('Pilih Galeri'),
                      ),
                      TextButton.icon(
                        onPressed: _useDemoSelfie,
                        icon: const Icon(LucideIcons.sparkles, size: 15),
                        label: const Text('Foto Demo Cepat'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: (_submitting || hasCheckedIn)
                                ? null
                                : () => _submitAttendance('masuk'),
                            icon: const Icon(LucideIcons.fingerprintPattern, size: 16),
                            label: Text(
                              isRejectedCheckIn
                                  ? 'Absen Ulang Masuk'
                                  : (hasCheckedIn ? 'Sudah Masuk' : 'Kirim Absen Masuk'),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.bgInverse),
                            onPressed: (_submitting || !hasCheckedIn || hasCheckedOut)
                                ? null
                                : () => _submitAttendance('keluar'),
                            icon: const Icon(LucideIcons.logOut, size: 16),
                            label: Text(hasCheckedOut ? 'Sudah Keluar' : 'Kirim Absen Keluar'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          if (_upcomingSchedules.isNotEmpty) ...[
            const Text(
              'Jadwal Shift Saya (dari Admin)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 10),
            ..._upcomingSchedules.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: WayconetCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.calendar, size: 16, color: AppColors.actionPrimary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formatDateId(s.tanggal, withDayName: true),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            Text(
                              '${s.shift?.namaShift ?? "-"} (${s.shift?.jamMulaiShort ?? ""}–${s.shift?.jamSelesaiShort ?? ""}) · ${s.wilayah?.namaWilayah ?? "-"}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          const Text(
            'Riwayat Absensi',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.danger))
          else if (_history.isEmpty)
            const WayconetCard(child: EmptyStateView(message: 'Belum ada riwayat absensi.'))
          else
            ..._history.take(10).map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: WayconetCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatDateId(item.tanggal, withDayName: true),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Masuk: ${formatTimeOnly(item.jamMasuk, withWib: true)} · Keluar: ${formatTimeOnly(item.jamKeluar, withWib: true)}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                                if (item.latMasuk != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'GPS: ${item.latMasuk!.toStringAsFixed(4)}, ${item.longMasuk!.toStringAsFixed(4)}${item.akurasiGpsMasuk != null ? " (±${item.akurasiGpsMasuk!.toStringAsFixed(0)} m)" : ""}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              StatusBadge(label: item.statusKehadiran),
                              const SizedBox(height: 5),
                              StatusBadge(label: item.statusVerifikasi),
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

class _AttendanceSlotTile extends StatelessWidget {
  final String title;
  final String time;
  final String coord;
  final String? accuracy;
  final String? photoUrl;

  const _AttendanceSlotTile({
    required this.title,
    required this.time,
    required this.coord,
    this.accuracy,
    this.photoUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary)),
              ),
              if (photoUrl != null && photoUrl!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: Image.network(
                      photoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(LucideIcons.image, size: 15, color: AppColors.textTertiary),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            time,
            style: AppTextStyles.tabular.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 3),
          Text(
            accuracy != null ? '$coord · $accuracy' : coord,
            style: const TextStyle(fontSize: 10.5, color: AppColors.textTertiary),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _GpsMetricCell extends StatelessWidget {
  final String label;
  final String value;

  const _GpsMetricCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.textTertiary)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
