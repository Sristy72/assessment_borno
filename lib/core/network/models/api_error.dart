class ApiErrorDetail {
  final String? field;
  final String message;

  const ApiErrorDetail({this.field, required this.message});

  factory ApiErrorDetail.fromJson(Map<String, dynamic> json) {
    return ApiErrorDetail(
      field: json['field'] as String?,
      message: json['message']?.toString() ?? 'Invalid value',
    );
  }
}

class ApiErrorBody {
  final String code;
  final String message;
  final List<ApiErrorDetail> details;
  final String? requestId;

  const ApiErrorBody({
    required this.code,
    required this.message,
    this.details = const [],
    this.requestId,
  });

  factory ApiErrorBody.fromJson(Map<String, dynamic> json) {
    final rawDetails = json['details'];
    final details = rawDetails is List
        ? rawDetails
            .whereType<Map<String, dynamic>>()
            .map(ApiErrorDetail.fromJson)
            .toList()
        : <ApiErrorDetail>[];

    return ApiErrorBody(
      code: json['code']?.toString() ?? 'UNKNOWN_ERROR',
      message: json['message']?.toString() ?? 'An unexpected error occurred',
      details: details,
      requestId: json['requestId']?.toString(),
    );
  }

  String get displayMessage {
    if (details.isEmpty) return message;
    final detailLines = details
        .map((d) => d.field != null ? '${d.field}: ${d.message}' : d.message)
        .join('\n');
    return '$message\n$detailLines';
  }
}

class PageMeta {
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;
  final String? nextCursor;
  final bool? hasMore;

  const PageMeta({
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.totalPages = 1,
    this.hasNext = false,
    this.hasPrev = false,
    this.nextCursor,
    this.hasMore,
  });

  factory PageMeta.fromJson(Map<String, dynamic> json) {
    return PageMeta(
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      total: (json['total'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      hasNext: json['hasNext'] as bool? ?? false,
      hasPrev: json['hasPrev'] as bool? ?? false,
      nextCursor: json['nextCursor']?.toString(),
      hasMore: json['hasMore'] as bool?,
    );
  }
}
