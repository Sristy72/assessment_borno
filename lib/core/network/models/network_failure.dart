import 'package:equatable/equatable.dart';
import 'api_error.dart';

class NetworkFailure extends Equatable {
  final String message;
  final int statusCode;
  final String? errorCode;
  final List<ApiErrorDetail> details;
  final int? retryAfterSeconds;

  const NetworkFailure({
    required this.message,
    required this.statusCode,
    this.errorCode,
    this.details = const [],
    this.retryAfterSeconds,
  });

  bool get isOffline =>
      this is NoInternetFailure ||
      this is ConnectionFailure ||
      this is TimeoutFailure;

  bool get isSessionRevoked =>
      errorCode == 'SESSION_REVOKED' ||
      errorCode == 'REFRESH_TOKEN_INVALID' ||
      errorCode == 'REFRESH_TOKEN_REUSED' ||
      errorCode == 'TOKEN_INVALID' ||
      errorCode == 'TOKEN_MISSING';

  @override
  List<Object?> get props => [
        message,
        statusCode,
        errorCode,
        retryAfterSeconds,
      ];
}

class ServerFailure extends NetworkFailure {
  const ServerFailure({
    required super.message,
    required super.statusCode,
    super.errorCode,
    super.details,
    super.retryAfterSeconds,
  });
}

class ConnectionFailure extends NetworkFailure {
  const ConnectionFailure({
    required super.message,
    super.statusCode = 0,
  }) : super(errorCode: 'CONNECTION_ERROR');
}

class TimeoutFailure extends NetworkFailure {
  const TimeoutFailure({
    required super.message,
    super.statusCode = 408,
  }) : super(errorCode: 'TIMEOUT');
}

class UnauthorizedFailure extends NetworkFailure {
  const UnauthorizedFailure({
    required super.message,
    super.statusCode = 401,
    super.errorCode,
  });
}

class ValidationFailure extends NetworkFailure {
  final List<String> errors;

  const ValidationFailure({
    required super.message,
    required this.errors,
    super.statusCode = 422,
    super.errorCode = 'VALIDATION_ERROR',
    super.details,
  });

  @override
  List<Object?> get props => [message, statusCode, errorCode, errors];
}

class NoInternetFailure extends NetworkFailure {
  const NoInternetFailure()
      : super(
          message: 'You are offline. Changes are saved locally and will sync.',
          statusCode: 0,
          errorCode: 'NO_INTERNET',
        );
}

class UnknownFailure extends NetworkFailure {
  const UnknownFailure({
    required super.message,
    super.statusCode = 0,
  }) : super(errorCode: 'UNKNOWN');
}
