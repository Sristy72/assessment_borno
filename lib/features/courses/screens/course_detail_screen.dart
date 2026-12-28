import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/common/widgets/sync_status_banner.dart';
import '../../../core/theme/app_colors.dart';
import '../../chat_screen/screens/course_chat_screen.dart';
import '../controller/learning_controller.dart';
import '../models/lms_models.dart';
import 'lesson_viewer_screen.dart';

class CourseDetailScreen extends StatefulWidget {
  final CourseModel course;
  const CourseDetailScreen({super.key, required this.course});

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  final _learningCtrl = Get.find<LearningController>();
  bool _loadingLessons = false;

  @override
  void initState() {
    super.initState();
    _fetchLessons();
  }

  Future<void> _fetchLessons() async {
    setState(() => _loadingLessons = true);
    await _learningCtrl.loadLessons(widget.course.id);
    if (mounted) setState(() => _loadingLessons = false);
  }

  IconData _lessonIcon(String type) {
    switch (type) {
      case 'video':
        return Icons.play_circle_outline_rounded;
      case 'audio':
        return Icons.headphones_rounded;
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      default:
        return Icons.article_outlined;
    }
  }

  String _fmtDuration(int? seconds) {
    if (seconds == null || seconds <= 0) return 'Reading';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return m > 0 ? '${m}m ${s}s' : '${s}s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.course.title),
        actions: [
          Obx(() {
            final _ = _learningCtrl.localDataRevision.value;
            final bookmarked = _learningCtrl.isBookmarked(widget.course.id);
            return IconButton(
              tooltip: bookmarked ? 'Remove Bookmark' : 'Bookmark',
              onPressed: () => _learningCtrl.toggleBookmark(widget.course.id),
              icon: Icon(
                bookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_outline_rounded,
                color: bookmarked ? AppColors.primaryButtonBright : null,
              ),
            );
          }),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchLessons,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.course.category} • ${widget.course.level.toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryButtonBright,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.course.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Instructor: ${widget.course.instructorName}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(widget.course.description),
                          const SizedBox(height: 16),
                          Obx(() {
                            final _ = _learningCtrl.localDataRevision.value;
                            final enrolled =
                                _learningCtrl.isEnrolled(widget.course.id);
                            final percent = _learningCtrl.completionPercent(
                              widget.course.id,
                            );

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (enrolled) ...[
                                  LinearProgressIndicator(
                                    value: percent / 100,
                                    minHeight: 7,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$percent% completed',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: enrolled
                                          ? OutlinedButton.icon(
                                              onPressed: () =>
                                                  _learningCtrl.toggleEnrollment(
                                                widget.course.id,
                                              ),
                                              icon: const Icon(
                                                Icons.check_circle_outline,
                                              ),
                                              label: const Text('Enrolled'),
                                            )
                                          : FilledButton.icon(
                                              onPressed: () =>
                                                  _learningCtrl.toggleEnrollment(
                                                widget.course.id,
                                              ),
                                              icon: const Icon(
                                                Icons.school_outlined,
                                              ),
                                              label: const Text('Enroll Now'),
                                            ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton.tonalIcon(
                                        onPressed: () => Get.to(
                                          () => CourseChatScreen(
                                            course: widget.course,
                                          ),
                                        ),
                                        icon: const Icon(Icons.forum_outlined),
                                        label: const Text('Class Chat'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text(
                        'Lessons',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (_loadingLessons)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Obx(() {
                    final _ = _learningCtrl.localDataRevision.value;
                    final lessons = _learningCtrl.getLessons(widget.course.id);

                    if (lessons.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Lessons will appear here after syncing.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: lessons.map((lesson) {
                        final prog = _learningCtrl.getLessonProgress(lesson.id);
                        final completed = prog?.isCompleted == true;
                        final enrolled =
                            _learningCtrl.isEnrolled(widget.course.id);
                        final locked = lesson.isLocked && !enrolled;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: completed
                                  ? AppColors.successGreen.withValues(alpha: 0.14)
                                  : AppColors.surfaceVariant,
                              child: Icon(
                                completed
                                    ? Icons.check_rounded
                                    : _lessonIcon(lesson.type),
                                color: completed
                                    ? AppColors.successGreen
                                    : AppColors.primaryButtonDeep,
                              ),
                            ),
                            title: Text(
                              '${lesson.position}. ${lesson.title}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${lesson.type.toUpperCase()} • ${_fmtDuration(lesson.durationSeconds)}'
                              '${prog != null && prog.positionSeconds > 0 && !completed ? ' • Resume ${prog.positionSeconds}s' : ''}'
                              '${lesson.content != null && lesson.content!.isNotEmpty ? ' • Offline text' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Icon(
                              locked
                                  ? Icons.lock_outline_rounded
                                  : Icons.chevron_right_rounded,
                              color: locked
                                  ? AppColors.primaryGray
                                  : AppColors.textSecondary,
                            ),
                            onTap: locked
                                ? () {
                                    Get.snackbar(
                                      'Enroll Required',
                                      'Enroll in this course to unlock all lessons.',
                                      snackPosition: SnackPosition.BOTTOM,
                                    );
                                  }
                                : () => Get.to(
                                      () => LessonViewerScreen(
                                        course: widget.course,
                                        lesson: lesson,
                                      ),
                                    ),
                          ),
                        );
                      }).toList(),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
