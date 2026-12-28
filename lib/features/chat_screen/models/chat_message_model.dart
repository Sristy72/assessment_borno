class ChatMessageModel {
  final String id;
  final int seq;
  final String clientId;
  final String courseId;
  final String userId;
  final String userName;
  final String body;
  final DateTime createdAt;
  final bool isPending;
  final bool isFailed;
  final String? errorMessage;

  const ChatMessageModel({
    required this.id,
    required this.seq,
    required this.clientId,
    required this.courseId,
    required this.userId,
    required this.userName,
    required this.body,
    required this.createdAt,
    this.isPending = false,
    this.isFailed = false,
    this.errorMessage,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id']?.toString() ?? '',
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      clientId: json['clientId']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      userName: json['userName']?.toString() ?? 'Student',
      body: json['body']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      isPending: json['isPending'] as bool? ?? false,
      isFailed: json['isFailed'] as bool? ?? false,
      errorMessage: json['errorMessage'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seq': seq,
        'clientId': clientId,
        'courseId': courseId,
        'userId': userId,
        'userName': userName,
        'body': body,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}
