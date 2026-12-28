import 'api_error.dart';

class BaseResponse<T> {
  final bool success;
  final String message;
  final T? data;
  final PageMeta? meta;
  final ApiErrorBody? error;

  const BaseResponse({
    required this.success,
    this.message = '',
    this.data,
    this.meta,
    this.error,
  });

  factory BaseResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic) fromJsonT,
  ) {
    final success = json['success'] as bool? ?? false;
    final rawMeta = json['meta'];
    final rawError = json['error'];

    return BaseResponse<T>(
      success: success,
      message: json['message']?.toString() ?? '',
      data: success && json.containsKey('data') && json['data'] != null
          ? fromJsonT(json['data'])
          : null,
      meta: rawMeta is Map<String, dynamic> ? PageMeta.fromJson(rawMeta) : null,
      error: rawError is Map<String, dynamic>
          ? ApiErrorBody.fromJson(rawError)
          : null,
    );
  }

  String get combinedErrorMessage {
    if (error != null) return error!.displayMessage;
    return message.isNotEmpty ? message : 'Request failed';
  }
}
