import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/common/widgets/sync_status_banner.dart';
import '../../../core/network/lms_websocket_client.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../courses/controller/learning_controller.dart';
import '../controller/chat_controller.dart';
import 'course_chat_screen.dart';

class ChatScreens extends StatelessWidget {
  const ChatScreens({super.key});

  @override
  Widget build(BuildContext context) {
    final learningCtrl = Get.find<LearningController>();
    final chatCtrl = Get.find<ChatController>();
    final ws = Get.find<LmsWebSocketClient>();
    final db = LocalDatabase.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Course Chats'),
        actions: [
          Obx(() {
            final state = ws.connectionState.value;
            final color = switch (state) {
              WsConnectionState.connected => AppColors.successGreen,
              WsConnectionState.connecting ||
              WsConnectionState.reconnecting =>
                AppColors.warningAmber,
              WsConnectionState.disconnected => AppColors.primaryGray,
            };
            return Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Chip(
                avatar: Icon(Icons.circle, size: 10, color: color),
                label: Text(
                  state == WsConnectionState.connected ? 'Live' : state.name,
                  style: const TextStyle(fontSize: 12),
                ),
                visualDensity: VisualDensity.compact,
              ),
            );
          }),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: Obx(() {
              learningCtrl.localDataRevision.value;
              chatCtrl.chatRevision.value;
              final enrolled = learningCtrl.enrolledCourses;
              final list =
                  enrolled.isNotEmpty ? enrolled : learningCtrl.courses;

              if (list.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Enroll in a course to join its class chat. Cached messages stay readable offline.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final course = list[index];
                  final msgs = chatCtrl.messagesFor(course.id);
                  final lastMsg = msgs.isNotEmpty ? msgs.last : null;
                  final pendingCount =
                      db.getChatOutbox(courseId: course.id).length;

                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primaryButtonBright
                            .withValues(alpha: 0.12),
                        child: const Icon(
                          Icons.forum_rounded,
                          color: AppColors.primaryButtonBright,
                        ),
                      ),
                      title: Text(
                        course.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        lastMsg != null
                            ? '${lastMsg.userName}: ${lastMsg.body}'
                            : 'Tap to open course discussion',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: pendingCount > 0
                          ? Badge(
                              label: Text('$pendingCount'),
                              child: const Icon(Icons.schedule_rounded),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          Get.to(() => CourseChatScreen(course: course)),
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}
