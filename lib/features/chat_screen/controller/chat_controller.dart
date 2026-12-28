import 'dart:async';
import 'package:get/get.dart';

import '../../../core/network/lms_websocket_client.dart';
import '../../../core/network/services/connectivity_service.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/utils/uuid_util.dart';
import '../../auth/controller/auth_controller.dart';
import '../models/chat_message_model.dart';
import '../repositories/chat_repository.dart';

class ChatController extends GetxController {
  final ChatRepository _repo;
  final LocalDatabase _db;
  final LmsWebSocketClient _ws;
  final ConnectivityService _connectivity;

  ChatController({
    ChatRepository? repo,
    LocalDatabase? db,
    LmsWebSocketClient? ws,
    ConnectivityService? connectivity,
  })  : _repo = repo ?? ChatRepository(),
        _db = db ?? LocalDatabase.instance,
        _ws = ws ?? LmsWebSocketClient.instance,
        _connectivity = connectivity ?? ConnectivityService.instance;

  final RxMap<String, List<ChatMessageModel>> messagesByCourse =
      <String, List<ChatMessageModel>>{}.obs;
  final RxMap<String, bool> hasMoreOlder = <String, bool>{}.obs;
  final RxMap<String, String> typingUserByCourse = <String, String>{}.obs;
  final RxBool isLoadingHistory = false.obs;
  final RxBool isFlushingOutbox = false.obs;
  final RxInt chatRevision = 0.obs;

  StreamSubscription<Map<String, dynamic>>? _wsEventsSub;
  StreamSubscription<bool>? _connSub;
  Worker? _wsStateWorker;
  final Map<String, Timer> _typingTimers = {};
  DateTime? _lastTypingSentAt;
  String? _activeCourseId;

  @override
  void onInit() {
    super.onInit();

    _wsEventsSub = _ws.events.listen(_handleWsEvent);

    _wsStateWorker = ever<WsConnectionState>(_ws.connectionState, (state) {
      if (state == WsConnectionState.connected) {
        flushPendingMessages();
        if (_activeCourseId != null) {
          catchUpCourse(_activeCourseId!);
        }
      }
    });

    _connSub = _connectivity.connectivityStream.listen((connected) {
      if (connected) {
        flushPendingMessages();
      }
    });
  }

  @override
  void onClose() {
    _wsEventsSub?.cancel();
    _connSub?.cancel();
    _wsStateWorker?.dispose();
    for (final timer in _typingTimers.values) {
      timer.cancel();
    }
    super.onClose();
  }

  List<ChatMessageModel> messagesFor(String courseId) {
    return messagesByCourse[courseId] ?? _repo.getLocalMessages(courseId);
  }

  void refreshCourseFromLocal(String courseId) {
    messagesByCourse[courseId] = _repo.getLocalMessages(courseId);
    chatRevision.value++;
  }

  Future<void> enterCourseChat(String courseId) async {
    _activeCourseId = courseId;
    refreshCourseFromLocal(courseId);
    _ws.subscribeCourse(courseId);
    await _ws.connect();
    await loadLatestOrCatchUp(courseId);
  }

  void leaveCourseChat(String courseId) {
    if (_activeCourseId == courseId) {
      _activeCourseId = null;
    }
    _ws.unsubscribeCourse(courseId);
  }

  Future<void> loadLatestOrCatchUp(String courseId) async {
    if (!_connectivity.isConnected) return;

    final lastSeq = _repo.getLastSeq(courseId);
    if (lastSeq > 0) {
      await catchUpCourse(courseId);
      return;
    }

    isLoadingHistory.value = true;
    try {
      final res = await _repo.fetchMessages(courseId: courseId, limit: 30);
      await res.fold((_) async {}, (success) async {
        for (final msg in success.data) {
          await _db.upsertChatMessage(courseId, msg.toJson());
        }
        hasMoreOlder[courseId] = success.meta?.hasMore ?? false;
        refreshCourseFromLocal(courseId);
      });
    } finally {
      isLoadingHistory.value = false;
    }
  }

  Future<void> catchUpCourse(String courseId) async {
    if (!_connectivity.isConnected) return;
    final lastSeq = _repo.getLastSeq(courseId);
    if (lastSeq <= 0) return;

    final res = await _repo.fetchMessages(
      courseId: courseId,
      after: lastSeq,
      limit: 100,
    );
    await res.fold((_) async {}, (success) async {
      for (final msg in success.data) {
        await _db.upsertChatMessage(courseId, msg.toJson());
      }
      refreshCourseFromLocal(courseId);
    });
  }

  Future<void> loadOlderMessages(String courseId) async {
    if (!_connectivity.isConnected || isLoadingHistory.value) return;
    final current = messagesFor(courseId).where((m) => !m.isPending).toList();
    if (current.isEmpty) return;
    final minSeq = current
        .map((m) => m.seq)
        .reduce((a, b) => a < b ? a : b);
    if (minSeq <= 1) {
      hasMoreOlder[courseId] = false;
      return;
    }

    isLoadingHistory.value = true;
    try {
      final res = await _repo.fetchMessages(
        courseId: courseId,
        before: minSeq,
        limit: 30,
      );
      await res.fold((_) async {}, (success) async {
        for (final msg in success.data) {
          await _db.upsertChatMessage(courseId, msg.toJson());
        }
        hasMoreOlder[courseId] = success.meta?.hasMore ?? false;
        refreshCourseFromLocal(courseId);
      });
    } finally {
      isLoadingHistory.value = false;
    }
  }

  Future<void> sendMessage(String courseId, String body) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return;

    final auth = Get.find<AuthController>();
    final user = auth.currentUser.value;
    final clientId = UuidUtil.v4();
    final now = DateTime.now().toUtc();

    final outboxEntry = {
      'id': clientId,
      'seq': 0,
      'clientId': clientId,
      'courseId': courseId,
      'userId': user?.id ?? '',
      'userName': user?.name ?? 'You',
      'body': trimmed,
      'createdAt': now.toIso8601String(),
      'isPending': true,
      'isFailed': false,
    };

    // Always write to local outbox first so message is never lost offline.
    await _db.enqueueChatMessage(outboxEntry);
    refreshCourseFromLocal(courseId);

    if (!_connectivity.isConnected) return;

    await _deliverSingleOutboxMessage(outboxEntry);
  }

  Future<void> retryMessage(ChatMessageModel message) async {
    final entry = {
      'id': message.clientId,
      'seq': 0,
      'clientId': message.clientId,
      'courseId': message.courseId,
      'userId': message.userId,
      'userName': message.userName,
      'body': message.body,
      'createdAt': message.createdAt.toUtc().toIso8601String(),
      'isPending': true,
      'isFailed': false,
    };
    await _db.enqueueChatMessage(entry);
    refreshCourseFromLocal(message.courseId);
    if (_connectivity.isConnected) {
      await _deliverSingleOutboxMessage(entry);
    }
  }

  Future<void> flushPendingMessages() async {
    if (isFlushingOutbox.value || !_connectivity.isConnected) return;
    final queue = _db.getChatOutbox();
    if (queue.isEmpty) return;

    isFlushingOutbox.value = true;
    try {
      for (final item in queue) {
        if (!_connectivity.isConnected) break;
        await _deliverSingleOutboxMessage(item);
      }
    } finally {
      isFlushingOutbox.value = false;
    }
  }

  Future<void> _deliverSingleOutboxMessage(Map<String, dynamic> entry) async {
    final courseId = entry['courseId']?.toString() ?? '';
    final clientId = entry['clientId']?.toString() ?? '';
    final body = entry['body']?.toString() ?? '';

    if (_ws.isConnected) {
      final sent = _ws.sendMessage(
        courseId: courseId,
        body: body,
        clientId: clientId,
        requestId: clientId,
      );
      if (sent) return;
    }

    final res = await _repo.sendMessageRest(
      courseId: courseId,
      body: body,
      clientId: clientId,
    );
    await res.fold(
      (failure) async {
        final failedEntry = Map<String, dynamic>.from(entry)
          ..['isFailed'] = !failure.isOffline
          ..['errorMessage'] = failure.message;
        await _db.enqueueChatMessage(failedEntry);
        refreshCourseFromLocal(courseId);
      },
      (success) async {
        await _db.removeQueuedChatMessage(clientId);
        await _db.upsertChatMessage(courseId, success.data.toJson());
        refreshCourseFromLocal(courseId);
      },
    );
  }

  Future<bool> deleteMessage(ChatMessageModel message) async {
    if (message.isPending) {
      await _db.removeQueuedChatMessage(message.clientId);
      refreshCourseFromLocal(message.courseId);
      return true;
    }

    final res = await _repo.deleteMessage(message.id);
    return await res.fold<Future<bool>>(
      (_) async => false,
      (_) async {
        await _db.deleteChatMessage(message.courseId, message.id);
        refreshCourseFromLocal(message.courseId);
        return true;
      },
    );
  }

  void sendTyping(String courseId) {
    final now = DateTime.now();
    if (_lastTypingSentAt != null &&
        now.difference(_lastTypingSentAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastTypingSentAt = now;
    _ws.sendTyping(courseId);
  }

  Future<void> _handleWsEvent(Map<String, dynamic> frame) async {
    final type = frame['type']?.toString() ?? '';
    final data = frame['data'];

    if (type == 'sync.changed') {
      if (Get.isRegistered<SyncEngine>()) {
        await SyncEngine.instance.syncNow(pushFirst: false);
      }
      return;
    }

    if (type == 'ack' && data is Map<String, dynamic>) {
      final msgJson = data['message'];
      if (msgJson is Map<String, dynamic>) {
        final msg = ChatMessageModel.fromJson(msgJson);
        await _db.removeQueuedChatMessage(msg.clientId);
        await _db.upsertChatMessage(msg.courseId, msg.toJson());
        refreshCourseFromLocal(msg.courseId);
      }
      return;
    }

    if (type == 'message.created' && data is Map<String, dynamic>) {
      final msg = ChatMessageModel.fromJson(data);
      await _db.removeQueuedChatMessage(msg.clientId);
      await _db.upsertChatMessage(msg.courseId, msg.toJson());
      refreshCourseFromLocal(msg.courseId);
      return;
    }

    if (type == 'message.deleted' && data is Map<String, dynamic>) {
      final id = data['id']?.toString() ?? '';
      final courseId = data['courseId']?.toString() ?? '';
      if (id.isNotEmpty && courseId.isNotEmpty) {
        await _db.deleteChatMessage(courseId, id);
        refreshCourseFromLocal(courseId);
      }
      return;
    }

    if (type == 'typing' && data is Map<String, dynamic>) {
      final courseId = data['courseId']?.toString() ?? '';
      final userId = data['userId']?.toString() ?? '';
      final userName = data['userName']?.toString() ?? 'Someone';
      final myId = Get.find<AuthController>().currentUser.value?.id;
      if (courseId.isEmpty || userId == myId) return;

      typingUserByCourse[courseId] = userName;
      _typingTimers[courseId]?.cancel();
      _typingTimers[courseId] = Timer(const Duration(seconds: 3), () {
        typingUserByCourse.remove(courseId);
      });
    }
  }
}
