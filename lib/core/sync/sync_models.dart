class OutboxMutation {
  final String mutationId;
  final String type;
  final int? baseRev;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final String status; // pending | conflict | rejected
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? conflictRecord;

  const OutboxMutation({
    required this.mutationId,
    required this.type,
    this.baseRev,
    required this.data,
    required this.createdAt,
    this.status = 'pending',
    this.errorCode,
    this.errorMessage,
    this.conflictRecord,
  });

  factory OutboxMutation.fromJson(Map<String, dynamic> json) {
    return OutboxMutation(
      mutationId: json['mutationId']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      baseRev: (json['baseRev'] as num?)?.toInt(),
      data: Map<String, dynamic>.from(
        (json['data'] as Map<dynamic, dynamic>?) ?? const {},
      ),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      status: json['status']?.toString() ?? 'pending',
      errorCode: json['errorCode'] as String?,
      errorMessage: json['errorMessage'] as String?,
      conflictRecord: json['conflictRecord'] is Map
          ? Map<String, dynamic>.from(json['conflictRecord'] as Map)
          : null,
    );
  }

  Map<String, dynamic> toStorageJson() => {
        'mutationId': mutationId,
        'type': type,
        if (baseRev != null) 'baseRev': baseRev,
        'data': data,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'status': status,
        if (errorCode != null) 'errorCode': errorCode,
        if (errorMessage != null) 'errorMessage': errorMessage,
        if (conflictRecord != null) 'conflictRecord': conflictRecord,
      };

  Map<String, dynamic> toApiPayload() => {
        'mutationId': mutationId,
        'type': type,
        if (baseRev != null) 'baseRev': baseRev,
        'data': data,
      };

  OutboxMutation copyWith({
    String? mutationId,
    int? baseRev,
    Map<String, dynamic>? data,
    String? status,
    String? errorCode,
    String? errorMessage,
    Map<String, dynamic>? conflictRecord,
  }) {
    return OutboxMutation(
      mutationId: mutationId ?? this.mutationId,
      type: type,
      baseRev: baseRev ?? this.baseRev,
      data: data ?? this.data,
      createdAt: createdAt,
      status: status ?? this.status,
      errorCode: errorCode ?? this.errorCode,
      errorMessage: errorMessage ?? this.errorMessage,
      conflictRecord: conflictRecord ?? this.conflictRecord,
    );
  }
}

class SyncChange {
  final String entity; // course | lesson | enrollment | progress | note | bookmark
  final String id;
  final String op; // upsert | delete
  final Map<String, dynamic>? record;

  const SyncChange({
    required this.entity,
    required this.id,
    required this.op,
    this.record,
  });

  factory SyncChange.fromJson(Map<String, dynamic> json) {
    return SyncChange(
      entity: json['entity']?.toString() ?? '',
      id: json['id']?.toString() ?? '',
      op: json['op']?.toString() ?? 'upsert',
      record: json['record'] is Map
          ? Map<String, dynamic>.from(json['record'] as Map)
          : null,
    );
  }
}
