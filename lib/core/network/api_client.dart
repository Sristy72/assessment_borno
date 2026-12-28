import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutx_core/core/debug_print.dart';

import 'constants/api_constants.dart';
import 'models/api_error.dart';
import 'models/base_response.dart';
import 'models/network_failure.dart';
import 'models/network_success.dart';
import 'services/auth_storage_service.dart';
import 'services/connectivity_service.dart';

typedef SessionInvalidatedCallback = Future<void> Function();

class ApiClient {
  late final Dio _dio;
  late final ConnectivityService _connectivityService;
  final AuthStorageService _authStorageService;

  Completer<bool>? _refreshCompleter;
  SessionInvalidatedCallback? onSessionInvalidated;

  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  ApiClient._internal({AuthStorageService? authStorageService})
      : _authStorageService = authStorageService ?? AuthStorageService() {
    _initialize();
  }

  void _initialize() {
    _connectivityService = ConnectivityService.instance;
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseDomain,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: ApiConstants.defaultHeaders,
        validateStatus: (status) => status != null && status < 400,
      ),
    );

    if (kDebugMode) {
      _dio.interceptors.add(_ApiLogInterceptor());
    }
  }

  ConnectivityService get connectivityService => _connectivityService;

  /// Ensures at most one `/auth/refresh` request runs at a time because
  /// refresh tokens on the LMS backend are single-use.
  Future<bool> refreshSessionTokens() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<bool>();
    try {
      final refreshToken = await _authStorageService.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        _refreshCompleter!.complete(false);
        return false;
      }

      final response = await _dio.post(
        ApiConstants.auth.refresh,
        data: {'refreshToken': refreshToken},
        options: Options(headers: ApiConstants.defaultHeaders),
      );

      final raw = response.data;
      if (raw is Map<String, dynamic> && raw['success'] == true) {
        final data = raw['data'] as Map<String, dynamic>;
        await _authStorageService.storeTokenPair(
          accessToken: data['accessToken'] as String,
          refreshToken: data['refreshToken'] as String,
          accessTokenExpiresAt: data['accessTokenExpiresAt'] as String?,
          sessionId: data['sessionId'] as String?,
        );
        if (kDebugMode) DPrint.info('Refreshed access + refresh token pair');
        _refreshCompleter!.complete(true);
        return true;
      }

      _refreshCompleter!.complete(false);
      return false;
    } on DioException catch (e) {
      final failure = _handleDioError(e);
      if (failure.isSessionRevoked) {
        await onSessionInvalidated?.call();
      }
      _refreshCompleter!.complete(false);
      return false;
    } catch (e) {
      DPrint.error('Token refresh failed: $e');
      _refreshCompleter!.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<Either<NetworkFailure, void>> _checkConnectivity() async {
    if (!_connectivityService.isConnected) {
      final actual = await _connectivityService.checkConnectivity();
      if (!actual) {
        return const Left(NoInternetFailure());
      }
    }
    return const Right(null);
  }

  Future<Either<NetworkFailure, NetworkSuccess<T>>> _request<T>({
    required String method,
    required String endpoint,
    required T Function(dynamic) fromJsonT,
    dynamic data,
    FormData? formData,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    bool requiresAuth = true,
    bool allowRefreshRetry = true,
  }) async {
    final connectivityCheck = await _checkConnectivity();
    if (connectivityCheck.isLeft()) {
      return connectivityCheck.fold(
        (failure) => Left(failure),
        (_) => const Left(NoInternetFailure()),
      );
    }

    try {
      // Proactively refresh if token is about to expire (and not calling refresh itself).
      if (requiresAuth &&
          endpoint != ApiConstants.auth.refresh &&
          await _authStorageService.isAccessTokenExpiringSoon()) {
        await refreshSessionTokens();
      }

      final requestOptions = await _buildOptions(
        options: options,
        method: method,
        requiresAuth: requiresAuth,
      );

      final response = await _dio.request(
        endpoint,
        data: formData ?? data,
        queryParameters: queryParameters,
        options: requestOptions,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );

      final statusCode = response.statusCode ?? 200;

      // Handle 204 No Content (logout, delete, password change, etc.)
      if (statusCode == 204 ||
          response.data == null ||
          response.data == '') {
        return Right(
          NetworkSuccess<T>(
            data: fromJsonT(null),
            message: 'Success',
            statusCode: statusCode,
          ),
        );
      }

      final raw = response.data;
      if (raw is Map<String, dynamic>) {
        final baseResponse = BaseResponse<T>.fromJson(raw, fromJsonT);
        if (baseResponse.success) {
          return Right(
            NetworkSuccess<T>(
              data: (baseResponse.data ?? fromJsonT(null)),
              message: baseResponse.message,
              statusCode: statusCode,
              meta: baseResponse.meta,
            ),
          );
        }

        return Left(
          ServerFailure(
            message: baseResponse.combinedErrorMessage,
            statusCode: statusCode,
            errorCode: baseResponse.error?.code,
            details: baseResponse.error?.details ?? const [],
          ),
        );
      }

      return Right(
        NetworkSuccess<T>(
          data: fromJsonT(raw),
          message: 'Success',
          statusCode: statusCode,
        ),
      );
    } on DioException catch (error) {
      final failure = _handleDioError(error);

      if (error.response?.statusCode == 401 &&
          requiresAuth &&
          allowRefreshRetry &&
          endpoint != ApiConstants.auth.refresh &&
          (failure.errorCode == 'TOKEN_EXPIRED' || failure.errorCode == null)) {
        final refreshed = await refreshSessionTokens();
        if (refreshed) {
          return _request<T>(
            method: method,
            endpoint: endpoint,
            fromJsonT: fromJsonT,
            data: data,
            formData: formData,
            queryParameters: queryParameters,
            options: options,
            cancelToken: cancelToken,
            onSendProgress: onSendProgress,
            onReceiveProgress: onReceiveProgress,
            requiresAuth: requiresAuth,
            allowRefreshRetry: false,
          );
        }
      }

      if (failure.isSessionRevoked && requiresAuth) {
        await onSessionInvalidated?.call();
      }

      return Left(failure);
    } catch (e) {
      DPrint.error('Unexpected ApiClient error: $e');
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  Future<Options> _buildOptions({
    Options? options,
    required String method,
    required bool requiresAuth,
  }) async {
    final headers = <String, dynamic>{
      ...?options?.headers,
    };

    if (requiresAuth) {
      final accessToken = await _authStorageService.getAccessToken();
      if (accessToken != null && accessToken.isNotEmpty) {
        headers['Authorization'] = 'Bearer $accessToken';
      }
    }

    return (options ?? Options()).copyWith(
      method: method,
      headers: headers,
    );
  }

  Future<Either<NetworkFailure, NetworkSuccess<T>>> get<T>({
    required String endpoint,
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic) fromJsonT,
    Options? options,
    CancelToken? cancelToken,
    bool requiresAuth = true,
  }) =>
      _request<T>(
        method: 'GET',
        endpoint: endpoint,
        fromJsonT: fromJsonT,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        requiresAuth: requiresAuth,
      );

  Future<Either<NetworkFailure, NetworkSuccess<T>>> post<T>({
    required String endpoint,
    dynamic data,
    FormData? formData,
    required T Function(dynamic) fromJsonT,
    Options? options,
    CancelToken? cancelToken,
    bool requiresAuth = true,
  }) =>
      _request<T>(
        method: 'POST',
        endpoint: endpoint,
        fromJsonT: fromJsonT,
        data: data,
        formData: formData,
        options: options,
        cancelToken: cancelToken,
        requiresAuth: requiresAuth,
      );

  Future<Either<NetworkFailure, NetworkSuccess<T>>> patch<T>({
    required String endpoint,
    dynamic data,
    required T Function(dynamic) fromJsonT,
    Options? options,
    CancelToken? cancelToken,
    bool requiresAuth = true,
  }) =>
      _request<T>(
        method: 'PATCH',
        endpoint: endpoint,
        fromJsonT: fromJsonT,
        data: data,
        options: options,
        cancelToken: cancelToken,
        requiresAuth: requiresAuth,
      );

  Future<Either<NetworkFailure, NetworkSuccess<T>>> put<T>({
    required String endpoint,
    dynamic data,
    required T Function(dynamic) fromJsonT,
    Options? options,
    CancelToken? cancelToken,
    bool requiresAuth = true,
  }) =>
      _request<T>(
        method: 'PUT',
        endpoint: endpoint,
        fromJsonT: fromJsonT,
        data: data,
        options: options,
        cancelToken: cancelToken,
        requiresAuth: requiresAuth,
      );

  Future<Either<NetworkFailure, NetworkSuccess<T>>> delete<T>({
    required String endpoint,
    dynamic data,
    required T Function(dynamic) fromJsonT,
    Options? options,
    CancelToken? cancelToken,
    bool requiresAuth = true,
  }) =>
      _request<T>(
        method: 'DELETE',
        endpoint: endpoint,
        fromJsonT: fromJsonT,
        data: data,
        options: options,
        cancelToken: cancelToken,
        requiresAuth: requiresAuth,
      );

  NetworkFailure _handleDioError(DioException error) {
    final response = error.response;
    if (response != null) {
      final statusCode = response.statusCode ?? 400;
      final retryAfterRaw = response.headers.value('retry-after');
      final retryAfter =
          retryAfterRaw != null ? int.tryParse(retryAfterRaw) : null;
      final rawData = response.data;

      if (rawData is Map<String, dynamic>) {
        final rawError = rawData['error'];
        if (rawError is Map<String, dynamic>) {
          final parsed = ApiErrorBody.fromJson(rawError);
          if (statusCode == 401) {
            return UnauthorizedFailure(
              message: parsed.message,
              statusCode: statusCode,
              errorCode: parsed.code,
            );
          }
          if (statusCode == 422 || parsed.code == 'VALIDATION_ERROR') {
            return ValidationFailure(
              message: parsed.displayMessage,
              errors: parsed.details.map((e) => e.message).toList(),
              statusCode: statusCode,
              errorCode: parsed.code,
              details: parsed.details,
            );
          }
          return ServerFailure(
            message: parsed.displayMessage,
            statusCode: statusCode,
            errorCode: parsed.code,
            details: parsed.details,
            retryAfterSeconds: retryAfter,
          );
        }

        if (rawData['message'] != null) {
          return ServerFailure(
            message: rawData['message'].toString(),
            statusCode: statusCode,
            retryAfterSeconds: retryAfter,
          );
        }
      }

      if (statusCode == 401) {
        return const UnauthorizedFailure(
          message: 'Session expired. Please log in again.',
          statusCode: 401,
        );
      }

      return ServerFailure(
        message: 'Server error ($statusCode)',
        statusCode: statusCode,
        retryAfterSeconds: retryAfter,
      );
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const TimeoutFailure(
          message: 'Connection timed out. Please try again.',
        );
      case DioExceptionType.connectionError:
        return const ConnectionFailure(
          message: 'No internet connection. Working offline.',
        );
      default:
        return UnknownFailure(
          message: error.message ?? 'Network request failed',
        );
    }
  }
}

class _ApiLogInterceptor extends Interceptor {
  static const _startTimeKey = '_api_log_start_ms';
  static const _sensitiveKeys = {
    'password',
    'currentPassword',
    'newPassword',
    'refreshToken',
    'accessToken',
    'token',
  };

  Object? _sanitize(Object? value) {
    if (value is Map) {
      return value.map((k, v) {
        if (_sensitiveKeys.contains(k.toString())) {
          return MapEntry(k, '***');
        }
        return MapEntry(k, _sanitize(v));
      });
    }
    if (value is List) {
      return value.map(_sanitize).toList();
    }
    return value;
  }

  String _truncate(String text, {int max = 1200}) {
    if (text.length <= max) return text;
    return '${text.substring(0, max)}... (truncated ${text.length - max} chars)';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startTimeKey] = DateTime.now().millisecondsSinceEpoch;
    final hasAuth = options.headers['Authorization'] != null;
    DPrint.log(
      '--> ${options.method} ${options.uri} [auth: ${hasAuth ? 'yes' : 'no'}]',
    );
    if (options.queryParameters.isNotEmpty) {
      DPrint.log('    query: ${options.queryParameters}');
    }
    if (options.data != null) {
      final sanitized = _sanitize(options.data);
      DPrint.log('    body: ${_truncate(sanitized.toString())}');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final start = response.requestOptions.extra[_startTimeKey] as int?;
    final elapsed = start != null
        ? '${DateTime.now().millisecondsSinceEpoch - start}ms'
        : '?ms';
    DPrint.info(
      '<-- ${response.statusCode} ${response.requestOptions.method} '
      '${response.requestOptions.uri} ($elapsed)',
    );
    if (response.data != null && response.data != '') {
      final sanitized = _sanitize(response.data);
      DPrint.log('    response: ${_truncate(sanitized.toString())}');
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final start = err.requestOptions.extra[_startTimeKey] as int?;
    final elapsed = start != null
        ? '${DateTime.now().millisecondsSinceEpoch - start}ms'
        : '?ms';
    final status = err.response?.statusCode?.toString() ?? err.type.name;
    DPrint.error(
      '<-- ERR $status ${err.requestOptions.method} '
      '${err.requestOptions.uri} ($elapsed)',
    );
    if (err.response?.data != null) {
      DPrint.error('    error body: ${_truncate(err.response!.data.toString())}');
    } else if (err.message != null) {
      DPrint.error('    message: ${err.message}');
    }
    handler.next(err);
  }
}
