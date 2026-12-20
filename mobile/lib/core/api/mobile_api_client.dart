import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'dart:typed_data';

import '../auth/mobile_session.dart';

class MobileApiClient {
  MobileApiClient()
    : _dio = Dio(
        BaseOptions(
          baseUrl: const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'https://assist.dimsumexpress.cloud/api/mobile/v1',
          ),
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          headers: const {
            'Accept': 'application/json',
            // Allows the temporary localtunnel used by development builds to
            // pass its browser warning page; harmless in production.
            'bypass-tunnel-reminder': '1',
          },
        ),
      ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          if (error.response?.statusCode == 401) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  String? _token;
  Future<void> Function()? onUnauthorized;

  void authenticate(String? token) {
    _token = token;
  }

  Future<MobileSession> login({
    required String email,
    required String password,
    required String device,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/sesion',
      data: {'email': email, 'password': password, 'dispositivo': device},
    );
    return MobileSession.fromLogin(response.data!);
  }

  Future<MobileSession> loginWithPin({required String pin, required String device}) async {
    final response = await _dio.post<Map<String, dynamic>>('/sesion/pin', data: {'pin': pin, 'dispositivo': device});
    return MobileSession.fromLogin(response.data!);
  }

  Future<void> configurePin({required String pin, required String device}) async {
    await post('/sesion/pin/configurar', {'pin': pin, 'dispositivo': device});
  }

  /// Rehydrates the profile and permissions from the API instead of trusting
  /// stale values persisted on the device.
  Future<MobileSession> refreshSession() async {
    final response = await get('/sesion');
    final user = response['usuario'] as Map<String, dynamic>;
    final accesses = (user['accesos'] as Map?)?.cast<String, dynamic>() ?? {};
    return MobileSession(
      token: _token!,
      name: user['nombre'] as String,
      canMark: accesses['marcacion'] == true,
      canVisit: accesses['visitas'] == true,
      avatarUrl: user['avatar_url'] as String?,
    );
  }

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      path,
      data: data,
      options: _options(),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> get(String path) async {
    final response = await _dio.get<Map<String, dynamic>>(
      path,
      options: _options(),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> getAttendanceRange(DateTimeRange range) async {
    final start = DateTime(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final end = DateTime(range.end.year, range.end.month, range.end.day);
    if (start.isAfter(end)) {
      throw ArgumentError(
        'La fecha inicial no puede ser posterior a la fecha final.',
      );
    }
    final query = {'desde': _date(start), 'hasta': _date(end)};
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/marcaciones',
        queryParameters: query,
        options: _options(),
      );
      return response.data!;
    } on DioException catch (error) {
      if (error.response?.statusCode != 405) rethrow;
      final response = await _dio.post<Map<String, dynamic>>(
        '/marcaciones',
        data: query,
        options: _options(),
      );
      return response.data!;
    }
  }

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<void> uploadAvatar(XFile image) async {
    final bytes = await image.readAsBytes();
    await _dio.post<void>(
      '/sesion/foto',
      data: FormData.fromMap({
        'foto': MultipartFile.fromBytes(bytes, filename: image.name),
      }),
      options: _options(),
    );
  }

  Future<Uint8List?> fetchAvatar() async {
    try {
      final response = await _dio.get<List<int>>(
        '/sesion/foto',
        options: _options(responseType: ResponseType.bytes),
      );
      return response.data == null ? null : Uint8List.fromList(response.data!);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> updatePassword({
    required String current,
    required String next,
  }) async {
    await _dio.post<void>(
      '/sesion/contrasena',
      data: {
        'password_actual': current,
        'password': next,
        'password_confirmation': next,
      },
      options: _options(),
    );
  }

  Future<void> logout() async {
    await _dio.delete<void>('/sesion', options: _options());
  }

  Options _options({ResponseType? responseType}) => Options(
    responseType: responseType,
    headers: {
      'bypass-tunnel-reminder': '1',
      if (_token != null) 'Authorization': 'Bearer $_token',
    },
  );

  static String messageFor(Object error) {
    if (error is ArgumentError && error.message is String) {
      return error.message as String;
    }
    if (error is DioException) {
      if (error.response?.statusCode == 401) {
        return 'Tu sesión expiró. Inicia sesión nuevamente.';
      }
      if (error.response?.statusCode == 403) {
        return 'No tienes permisos para realizar esta acción.';
      }
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final errors = data['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
        }
        if (data['message'] is String) return data['message'] as String;
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.connectionError) {
        return 'No pudimos conectarnos. Revisa tu conexión e inténtalo nuevamente.';
      }
    }
    return 'No se pudo completar la operación. Inténtalo nuevamente.';
  }
}
