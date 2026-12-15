import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wayconet_app/core/network/dio_client.dart';
import 'package:wayconet_app/core/router/app_router.dart';
import 'package:wayconet_app/features/auth/providers/auth_provider.dart';
import 'package:wayconet_app/main.dart';

Dio _createStubDio({required Map<String, dynamic> meUserJson}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final path = options.path;
        if (path == '/auth/me') {
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {'data': meUserJson},
          ));
          return;
        }
        if (path == '/notifications') {
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {'unread_count': 0, 'data': []},
          ));
          return;
        }
        handler.resolve(Response(
          requestOptions: options,
          statusCode: 200,
          data: {'data': []},
        ));
      },
    ),
  );
  return dio;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('WayconetApp renders Figma login screen when unauthenticated', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: WayconetApp()));
    await tester.pumpAndSettle();

    expect(find.text('Wayconet'), findsOneWidget);
    expect(find.text('Masuk ke Admin Dashboard'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Teknisi shell preserves selected tab when refreshMe updates user', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({kAuthTokenKey: 'test-token-teknisi'});
    final stubDio = _createStubDio(meUserJson: {
      'id': 10,
      'nama': 'Dimas Saputra',
      'email': 'dimas@wayconet.id',
      'role': 'teknisi',
      'teknisi': {
        'id': 1,
        'id_user': 10,
        'kode_teknisi': 'TK-009',
        'no_hp': '081234567890',
        'status_duty': 'on_duty',
        'kuota_izin_tahunan': 12,
        'wilayah_default': {
          'id': 1,
          'nama_wilayah': 'Gunung Anyar',
          'latitude': -7.3384,
          'longitude': 112.7956,
          'radius_meter': 500,
        },
      },
    });

    final container = ProviderContainer(
      overrides: [dioProvider.overrideWithValue(stubDio)],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WayconetApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    // Beranda is default tab (index 0)
    expect(find.text('Dimas Saputra'), findsOneWidget);
    expect(find.text('Kehadiran Bulan Ini'), findsOneWidget);
    final routerBefore = container.read(appRouterProvider);

    // Switch to Tiket tab (index 2)
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Tiket')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Daftar Tiket Penugasan'), findsOneWidget);

    // Trigger refreshMe() which previously recreated GoRouter and reset tab back to 0
    await tester.runAsync(() => container.read(authProvider.notifier).refreshMe());
    await tester.pump(const Duration(milliseconds: 200));

    final routerAfter = container.read(appRouterProvider);
    expect(identical(routerBefore, routerAfter), isTrue);
    expect(find.text('Daftar Tiket Penugasan'), findsOneWidget);

    // Switch to Izin / Sakit tab (index 3) and refresh again
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Izin / Sakit')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Kuota Izin Tahunan'), findsOneWidget);

    await tester.runAsync(() => container.read(authProvider.notifier).refreshMe());
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Kuota Izin Tahunan'), findsOneWidget);

    // Dispose widget tree & container timers cleanly before test exits
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.pump();
  });

  testWidgets('Pelanggan shell preserves Tagihan tab when refreshMe updates user', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({kAuthTokenKey: 'test-token-pelanggan'});
    final stubDio = _createStubDio(meUserJson: {
      'id': 20,
      'nama': 'Budi Santoso',
      'email': 'budi@gmail.com',
      'role': 'pelanggan',
      'pelanggan': {
        'id': 5,
        'id_user': 20,
        'alamat': 'Jl. Rungkut Asri No. 12',
        'id_wilayah': 1,
        'id_paket': 1,
        'status_langganan': 'aktif',
        'wilayah': {
          'id': 1,
          'nama_wilayah': 'Rungkut',
          'latitude': -7.319,
          'longitude': 112.783,
          'radius_meter': 500,
        },
        'paket': {
          'id': 1,
          'nama_paket': 'Home 20 Mbps',
          'kecepatan_mbps': 20,
          'harga': 250000,
        },
      },
    });

    final container = ProviderContainer(
      overrides: [dioProvider.overrideWithValue(stubDio)],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WayconetApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    // Beranda is default tab (index 0)
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Pantauan Progres Tiket Terakhir'), findsOneWidget);
    final routerBefore = container.read(appRouterProvider);

    // Switch to Tagihan tab (index 3)
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Tagihan')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Status Pembayaran Anda'), findsOneWidget);

    // Trigger refreshMe() and confirm it stays on Tagihan tab
    await tester.runAsync(() => container.read(authProvider.notifier).refreshMe());
    await tester.pump(const Duration(milliseconds: 200));

    final routerAfter = container.read(appRouterProvider);
    expect(identical(routerBefore, routerAfter), isTrue);
    expect(find.text('Status Pembayaran Anda'), findsOneWidget);

    // Dispose widget tree & container timers cleanly before test exits
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.pump();
  });
}
