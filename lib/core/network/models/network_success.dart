import 'package:equatable/equatable.dart';
import 'api_error.dart';

class NetworkSuccess<T> extends Equatable {
  final T data;
  final String message;
  final int statusCode;
  final PageMeta? meta;

  const NetworkSuccess({
    required this.data,
    required this.message,
    required this.statusCode,
    this.meta,
  });

  @override
  List<Object?> get props => [data, message, statusCode, meta];
}
