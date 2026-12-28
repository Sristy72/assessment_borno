import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/common/widgets/sync_status_banner.dart';
import '../../../core/network/lms_websocket_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/controller/auth_controller.dart';
import '../../courses/models/lms_models.dart';
import '../controller/chat_controller.dart';
import '../models/chat_message_model.dart';

class CourseChatScreen extends StatefulWidget {
  final CourseModel course;
  const CourseChatScreen({super.key, required this.course});

  @override
  State<CourseChatScreen> createState() => _CourseChatScreenState();
}

class _CourseChatScreenState extends State<CourseChatScreen> {
  final _chatCtrl = Get.find<ChatController>();
  final _authCtrl = Get.find<AuthController>();
  final _ws = Get.find<LmsWebSocketClient>();
  final _msgController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _chatCtrl.enterCourseChat(widget.course.id);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels <= 80 &&
        (_chatCtrl.hasMoreOlder[widget.course.id] ?? false)) {
      _chatCtrl.loadOlderMessages(widget.course.id);
    }
  }

  @override
  void dispose() {
    _chatCtrl.leaveCourseChat(widget.course.id);
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    await _chatCtrl.sendMessage(widget.course.id, text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final myUserId = _authCtrl.currentUser.value?.id;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.course.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
            Obx(() {
              final state = _ws.connectionState.value;
              final typing = _chatCtrl.typingUserByCourse[widget.course.id];
              if (typing != null && typing.isNotEmpty) {
                return Text(
                  '$typing is typing...',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primaryButtonBright,
                  ),
                );
              }
              final statusLabel = switch (state) {
                WsConnectionState.connected => 'Live class chat',
                WsConnectionState.connecting => 'Connecting...',
                WsConnectionState.reconnecting => 'Reconnecting...',
                WsConnectionState.disconnected =>
                  'Offline • Messages queued locally',
              };
              return Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: state == WsConnectionState.connected
                      ? AppColors.successGreen
                      : AppColors.textSecondary,
                ),
              );
            }),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sync chat',
            onPressed: () => _chatCtrl.loadLatestOrCatchUp(widget.course.id),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: Obx(() {
              final _ = _chatCtrl.chatRevision.value;
              final messages = _chatCtrl.messagesFor(widget.course.id);

              if (messages.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.forum_outlined,
                          size: 46,
                          color: AppColors.primaryGray,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No messages yet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Ask a question or start discussing with classmates. Works offline too!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(14),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final msg = messages[index];
                  final isMine = msg.userId == myUserId;
                  return _MessageBubble(
                    message: msg,
                    isMine: isMine,
                    onRetry: () => _chatCtrl.retryMessage(msg),
                    onDelete: isMine
                        ? () => _chatCtrl.deleteMessage(msg)
                        : null,
                  );
                },
              );
            }),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      minLines: 1,
                      maxLines: 4,
                      onChanged: (_) => _chatCtrl.sendTyping(widget.course.id),
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Write a message...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessageModel message;
  final bool isMine;
  final VoidCallback onRetry;
  final VoidCallback? onDelete;

  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.onRetry,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final time = message.createdAt.toLocal();
    final timeStr =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onDelete == null
            ? null
            : () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete message?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) onDelete!();
              },
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isMine ? AppColors.primaryButtonBright : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: isMine ? null : Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMine)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    message.userName,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryButtonDeep,
                    ),
                  ),
                ),
              Text(
                message.body,
                style: TextStyle(
                  color: isMine ? Colors.white : AppColors.primaryBlack,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isMine ? Colors.white70 : AppColors.textSecondary,
                    ),
                  ),
                  if (message.isFailed) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onRetry,
                      child: const Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 13,
                            color: Color(0xFFFCA5A5),
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Failed • Tap to retry',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFFFCA5A5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (message.isPending) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 3),
                    const Text(
                      'Queued',
                      style: TextStyle(fontSize: 10.5, color: Colors.white70),
                    ),
                  ] else if (isMine) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.done_all_rounded,
                      size: 13,
                      color: Colors.white70,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
