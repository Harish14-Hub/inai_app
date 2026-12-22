import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'endpoints.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code});
  final String message;
  final int? statusCode;
  final String? code;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  static String get baseUrl => Endpoints.baseUrl;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _accessToken;

  late final Dio _dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 90),
      headers: {'Content-Type': 'application/json'},
    ),
  )..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Optional-auth calls attach the token when one is saved so
          // the backend can link the request to the user, but they
          // must also work logged out. `skipAuth` forces an anonymous
          // retry (see postOptionalAuth).
          if (options.extra['skipAuth'] == true) {
            options.headers.remove('Authorization');
          } else if (_accessToken != null) {
            options.headers['Authorization'] = 'Bearer $_accessToken';
          }
          handler.next(options);
        },
      ),
    );

  Future<void> init() async {
    _accessToken = await _storage.read(key: 'accessToken');
  }

  bool get hasToken => _accessToken != null;

  Future<void> saveTokens(String accessToken, [String? refreshToken]) async {
    _accessToken = accessToken;
    await _storage.write(key: 'accessToken', value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: 'refreshToken', value: refreshToken);
    }
  }

  Future<void> clearTokens() async {
    _accessToken = null;
    await _storage.delete(key: 'accessToken');
    await _storage.delete(key: 'refreshToken');
  }

  dynamic _unwrap(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  ApiException _error(DioException e) {
    final data = e.response?.data;
    String message = 'Something went wrong. Please try again.';
    String? code;
    if (data is Map) {
      message = (data['error'] ?? data['message'] ?? message).toString();
      code = data['code']?.toString();
    } else if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout) {
      message = "Cannot reach the server. Check your connection and try again.";
    }
    return ApiException(message, statusCode: e.response?.statusCode, code: code);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      return _unwrap(await _dio.get(path, queryParameters: query));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      _post(path, body, optionalAuth: false);

  /// Public call that still links to the signed-in user when a token
  /// is saved (device registration). Logged out it sends no auth
  /// header; if a stale saved token is rejected with 401 it retries
  /// once anonymously, so registration never fails just because the
  /// saved session expired.
  Future<dynamic> postOptionalAuth(String path,
          [Map<String, dynamic>? body]) =>
      _post(path, body, optionalAuth: true);

  Future<dynamic> _post(
    String path,
    Map<String, dynamic>? body, {
    required bool optionalAuth,
  }) async {
    try {
      return _unwrap(await _dio.post(
        path,
        data: body,
        options: Options(extra: {'optionalAuth': optionalAuth}),
      ));
    } on DioException catch (e) {
      final staleTokenRejected = optionalAuth &&
          e.response?.statusCode == 401 &&
          _accessToken != null;
      if (!staleTokenRejected) throw _error(e);
      try {
        return _unwrap(await _dio.post(
          path,
          data: body,
          options: Options(
            extra: {'optionalAuth': true, 'skipAuth': true},
          ),
        ));
      } on DioException catch (retryError) {
        throw _error(retryError);
      }
    }
  }

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) async {
    try {
      return _unwrap(await _dio.patch(path, data: body));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<dynamic> put(String path, [Map<String, dynamic>? body]) async {
    try {
      return _unwrap(await _dio.put(path, data: body));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Future<dynamic> delete(String path,
      {Map<String, dynamic>? body, Map<String, dynamic>? query}) async {
    try {
      return _unwrap(
          await _dio.delete(path, data: body, queryParameters: query));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  /// Binary download (PDF / CSV / PNG exports), auth header included.
  Future<Uint8List> getBytes(String path,
      {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (e) {
      throw _error(e);
    }
  }
}
