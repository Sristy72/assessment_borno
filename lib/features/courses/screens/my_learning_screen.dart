import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/common/widgets/sync_status_banner.dart';
import '../../../core/theme/app_colors.dart';
import '../controller/learning_controller.dart';
import 'course_detail_screen.dart';

class MyLearningScreen extends StatelessWidget {
  const MyLearningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final learningCtrl = Get.find<LearningController>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Learning'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Enrolled'),
              Tab(text: 'Bookmarked'),
            ],
          ),
        ),
        body: Column(
          children: [
            const SyncStatusBanner(),
            Expanded(
              child: TabBarView(
                children: [
                  _CourseCollectionView(
                    learningCtrl: learningCtrl,
                    isEnrolledTab: true,
                  ),
                  _CourseCollectionView(
                    learningCtrl: learningCtrl,
                    isEnrolledTab: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseCollectionView extends StatelessWidget {
  final LearningController learningCtrl;
  final bool isEnrolledTab;

  const _CourseCollectionView({
    required this.learningCtrl,
    required this.isEnrolledTab,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = learningCtrl.localDataRevision.value;
      final items = isEnrolledTab
          ? learningCtrl.enrolledCourses
          : learningCtrl.bookmarkedCourses;

      if (items.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              isEnrolledTab
                  ? 'No enrolled courses yet. Explore courses on Home and enroll even while offline!'
                  : 'No bookmarked courses yet. Tap the bookmark icon on any course.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: learningCtrl.refreshAll,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final course = items[index];
            final percent = learningCtrl.completionPercent(course.id);
            final lessonsCount = learningCtrl.getLessons(course.id).length;

            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Get.to(() => CourseDetailScreen(course: course)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryButtonBright
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              course.category,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryButtonBright,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            lessonsCount > 0
                                ? Icons.offline_pin_rounded
                                : Icons.cloud_download_outlined,
                            size: 18,
                            color: lessonsCount > 0
                                ? AppColors.successGreen
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            lessonsCount > 0
                                ? '$lessonsCount lessons cached'
                                : 'Tap to cache lessons',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        course.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'By ${course.instructorName} • ${course.level}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (isEnrolledTab) ...[
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: percent / 100,
                          borderRadius: BorderRadius.circular(6),
                          minHeight: 7,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$percent% complete',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    });
  }
}
