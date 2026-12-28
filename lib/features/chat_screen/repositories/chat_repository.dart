import '../../../core/network/api_client.dart';
import '../../../core/network/constants/api_constants.dart';
import '../../../core/network/network_result.dart';
import '../../../core/storage/local_database.dart';
import '../models/chat_message_model.dart';

class ChatRepository {
  final ApiClient _apiClient;
  final LocalDatabase _db;

  ChatRepository({ApiClient? apiClient, LocalDatabase? db})
      : _apiClient = apiClient ?? ApiClient(),
        _db = db ?? LocalDatabase.instance;

  List<ChatMessageModel> getLocalMessages(String courseId) {
    final synced = _db
        .getChatMessages(courseId)
        .map(ChatMessageModel.fromJson)
        .toList();

    final pending = _db
        .getChatOutbox(courseId: courseId)
        .map(ChatMessageModel.fromJson)
        .where(
          (p) => !synced.any((s) => s.clientId == p.clientId),
        )
        .toList();

    final combined = [...synced, ...pending];
    combined.sort((a, b) {
      if (a.isPending != b.isPending) return a.isPending ? 1 : -1;
      if (!a.isPending && !b.isPending && a.seq != b.seq) {
        return a.seq.compareTo(b.seq);
      }
      return a.createdAt.compareTo(b.createdAt);
    });
    return combined;
  }

  int getLastSeq(String courseId) => _db.getLastChatSeq(courseId);

  NetworkResult<List<ChatMessageModel>> fetchMessages({
    required String courseId,
    int? before,
    int? after,
    int limit = 30,
  }) {
    return _apiClient.get<List<ChatMessageModel>>(
      endpoint: ApiConstants.courses.messages(courseId),
      queryParameters: {
        if (before != null) 'before': before,
        if (after != null) 'after': after,
        'limit': limit,
      },
      fromJsonT: (json) => (json as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageModel.fromJson)
          .toList(),
    );
  }

  NetworkResult<ChatMessageModel> sendMessageRest({
    required String courseId,
    required String body,
    required String clientId,
  }) {
    return _apiClient.post<ChatMessageModel>(
      endpoint: ApiConstants.courses.messages(courseId),
      data: {
        'body': body,
        'clientId': clientId,
      },
      fromJsonT: (json) =>
          ChatMessageModel.fromJson(json as Map<String, dynamic>),
    );
  }

  NetworkResult<void> deleteMessage(String messageId) {
    return _apiClient.delete<void>(
      endpoint: ApiConstants.courses.deleteMessage(messageId),
      fromJsonT: (_) {},
    );
  }
}
