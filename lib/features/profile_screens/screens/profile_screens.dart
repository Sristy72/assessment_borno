import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/common/widgets/sync_status_banner.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/controller/auth_controller.dart';
import '../../auth/screens/change_password.dart';
import '../../auth/screens/edit_profile_screen.dart';
import '../../auth/screens/sessions_screen.dart';
import '../../courses/controller/learning_controller.dart';
import '../../courses/screens/sync_center_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();
    final learningCtrl = Get.find<LearningController>();
    final sync = Get.find<SyncEngine>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Obx(() {
                  final user = authCtrl.currentUser.value;
                  final enrolledCount = learningCtrl.enrolledCourses.length;
                  final bookmarksCount = learningCtrl.bookmarkedCourses.length;

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: AppColors.primaryButtonBright
                                .withValues(alpha: 0.14),
                            child: Text(
                              (user?.name.isNotEmpty == true
                                      ? user!.name[0]
                                      : 'S')
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryButtonBright,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.name ?? 'Student',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  user?.email ?? '',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Role: ${user?.role ?? 'student'} • $enrolledCount enrolled • $bookmarksCount saved',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryButtonDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.sync_rounded),
                        title: const Text('Offline Sync'),
                        subtitle: Obx(
                          () => Text(
                            sync.isSyncing.value
                                ? 'Syncing...'
                                : (sync.pendingCount.value > 0
                                    ? '${sync.pendingCount.value} pending change(s)'
                                    : 'Up to date'),
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Get.to(() => const SyncCenterScreen()),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('Edit Profile'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Get.to(() => const EditProfileScreen()),
                      ),

                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.lock_reset_rounded),
                        title: const Text('Change Password'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Get.to(() => const ChangePasswordScreen()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Obx(
                  () => OutlinedButton.icon(
                    onPressed: authCtrl.isLoading.value
                        ? null
                        : () => authCtrl.logout(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red,
                      side: const BorderSide(color: AppColors.red),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Log Out'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
