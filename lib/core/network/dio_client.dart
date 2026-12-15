import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

const String kAuthTokenKey = 'wayconet_auth_token';
const String kBaseUrlKey = 'wayconet_base_url';

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        options.baseUrl = AppConfig.baseUrl;
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString(kAuthTokenKey);
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ),
  );

  return dio;
});

String extractApiError(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      if (data['errors'] is Map) {
        final errorsMap = data['errors'] as Map;
        for (final entry in errorsMap.entries) {
          final val = entry.value;
          if (val is List && val.isNotEmpty) {
            return val.first.toString();
          }
        }
      }
      if (data['message'] != null && data['message'].toString().isNotEmpty) {
        return data['message'].toString();
      }
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError) {
      return 'Tidak dapat terhubung ke server (${AppConfig.baseUrl}). Pastikan backend Laravel berjalan.';
    }
    final status = error.response?.statusCode;
    if (status == 401) return 'Sesi tidak valid atau telah berakhir. Silakan login ulang.';
    if (status == 403) return 'Akses ditolak. Role Anda tidak memiliki izin untuk aksi ini.';
    if (status == 404) return 'Data tidak ditemukan pada server.';
    return error.message ?? 'Terjadi kesalahan jaringan.';
  }
  return error.toString();
}
