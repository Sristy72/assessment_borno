import '../../../core/network/api_client.dart';
import '../../../core/network/constants/api_constants.dart';
import '../../../core/network/network_result.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/utils/uuid_util.dart';
import '../models/lms_models.dart';

class LearningRepository {
  final ApiClient _apiClient;
  final LocalDatabase _db;
  final SyncEngine _syncEngine;

  LearningRepository({
    ApiClient? apiClient,
    LocalDatabase? db,
    SyncEngine? syncEngine,
  })  : _apiClient = apiClient ?? ApiClient(),
        _db = db ?? LocalDatabase.instance,
        _syncEngine = syncEngine ?? SyncEngine.instance;

  List<CourseModel> getLocalCourses() {
    final list = _db.getCourses().map(CourseModel.fromJson).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  CourseModel? getLocalCourse(String courseId) {
    final raw = _db.getCourse(courseId);
    return raw != null ? CourseModel.fromJson(raw) : null;
  }

  bool isEnrolled(String courseId) => _db.isEnrolled(courseId);

  bool isBookmarked(String courseId) => _db.isBookmarked(courseId);

  List<LessonModel> getLocalLessons(String courseId) {
    return _db.getLessonsForCourse(courseId).map(LessonModel.fromJson).toList();
  }

  ProgressModel? getLocalProgress(String lessonId) {
    final raw = _db.getProgressForLesson(lessonId);
    return raw != null ? ProgressModel.fromJson(raw) : null;
  }

  List<NoteModel> getLocalNotesForLesson(String lessonId) {
    return _db.getNotesForLesson(lessonId).map(NoteModel.fromJson).toList();
  }

  int getCourseCompletionPercent(String courseId) {
    final lessons = getLocalLessons(courseId);
    if (lessons.isEmpty) return 0;
    var completed = 0;
    for (final lesson in lessons) {
      final prog = getLocalProgress(lesson.id);
      if (prog?.isCompleted == true) completed++;
    }
    return ((completed / lessons.length) * 100).round();
  }

  int getCompletedLessonCount(String courseId) {
    final lessons = getLocalLessons(courseId);
    var completed = 0;
    for (final lesson in lessons) {
      if (getLocalProgress(lesson.id)?.isCompleted == true) completed++;
    }
    return completed;
  }

  /// Fetches published courses from API (kept in memory for catalog browsing)
  /// and only persists enrolled courses into Hive.
  Future<List<CourseModel>> fetchCatalogCoursesFromApi() async {
    final res = await _apiClient.get<List<CourseModel>>(
      endpoint: ApiConstants.courses.list,
      queryParameters: {'page': 1, 'limit': 100},
      fromJsonT: (json) => (json as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(CourseModel.fromJson)
          .toList(),
    );

    return res.fold(
      (_) => getLocalCourses(),
      (success) async {
        for (final course in success.data) {
          if (_db.isEnrolled(course.id)) {
            await _db.upsertCourse(course.toJson());
          }
        }
        return success.data;
      },
    );
  }

  /// Fetches course lessons from API when online.
  /// Only caches lessons in Hive if the course is enrolled.
  Future<List<LessonModel>> fetchLessons(String courseId) async {
    final res = await _apiClient.get<List<LessonModel>>(
      endpoint: ApiConstants.courses.lessons(courseId),
      fromJsonT: (json) => (json as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(LessonModel.fromJson)
          .toList(),
    );

    return res.fold(
      (_) => getLocalLessons(courseId),
      (success) async {
        if (_db.isEnrolled(courseId)) {
          for (final lesson in success.data) {
            await _db.upsertLesson(lesson.toJson());
          }
        }
        return success.data;
      },
    );
  }

  NetworkResult<Map<String, dynamic>> fetchLessonPlayback(String lessonId) {
    return _apiClient.get<Map<String, dynamic>>(
      endpoint: ApiConstants.courses.lessonPlayback(lessonId),
      fromJsonT: (json) => (json as Map<String, dynamic>?) ?? const {},
    );
  }

  // -------------------- Offline-First Mutations --------------------

  Future<void> toggleEnrollment(
    String courseId, {
    CourseModel? course,
  }) async {
    final currentlyEnrolled = _db.isEnrolled(courseId);
    final now = DateTime.now().toUtc().toIso8601String();

    if (currentlyEnrolled) {
      await _db.deleteEnrollmentByIdOrCourse(courseId);
      await _db.deleteCourse(courseId);
      await _db.deleteLessonsForCourse(courseId);
      await _syncEngine.enqueueMutation(
        type: 'enrollment.delete',
        data: {'courseId': courseId},
      );
    } else {
      await _db.upsertEnrollment({
        'id': UuidUtil.v4(),
        'courseId': courseId,
        'rev': 0,
        'createdAt': now,
        'updatedAt': now,
      });
      if (course != null) {
        await _db.upsertCourse(course.toJson());
      }
      await _syncEngine.enqueueMutation(
        type: 'enrollment.upsert',
        data: {'courseId': courseId},
      );
      await fetchLessons(courseId);
    }
  }

  Future<void> toggleBookmark(String courseId) async {
    final currentlyBookmarked = _db.isBookmarked(courseId);
    final now = DateTime.now().toUtc().toIso8601String();

    if (currentlyBookmarked) {
      await _db.deleteBookmarkByIdOrCourse(courseId);
      await _syncEngine.enqueueMutation(
        type: 'bookmark.delete',
        data: {'courseId': courseId},
      );
    } else {
      await _db.upsertBookmark({
        'id': UuidUtil.v4(),
        'courseId': courseId,
        'rev': 0,
        'createdAt': now,
        'updatedAt': now,
      });
      await _syncEngine.enqueueMutation(
        type: 'bookmark.upsert',
        data: {'courseId': courseId},
      );
    }
  }

  Future<void> saveLessonProgress({
    required String lessonId,
    required int positionSeconds,
    required bool completed,
    bool immediateSync = false,
  }) async {
    final now = DateTime.now().toUtc();
    final existing = getLocalProgress(lessonId);
    final isNowCompleted = completed || (existing?.isCompleted == true);

    final record = {
      'id': existing?.id ?? UuidUtil.v4(),
      'lessonId': lessonId,
      'positionSeconds': positionSeconds,
      'status': isNowCompleted ? 'completed' : 'in_progress',
      'rev': existing?.rev ?? 0,
      'clientUpdatedAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    };

    await _db.upsertProgress(record);
    await _syncEngine.enqueueMutation(
      type: 'progress.upsert',
      data: {
        'lessonId': lessonId,
        'positionSeconds': positionSeconds,
        'completed': isNowCompleted,
        'clientUpdatedAt': now.toIso8601String(),
      },
      debounce: immediateSync ? null : const Duration(seconds: 3),
    );
  }

  Future<void> createNote({
    required String lessonId,
    required String body,
    int? atSeconds,
  }) async {
    final id = UuidUtil.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final record = {
      'id': id,
      'lessonId': lessonId,
      'body': body.trim(),
      'atSeconds': atSeconds,
      'rev': 0,
      'createdAt': now,
      'updatedAt': now,
    };

    await _db.upsertNote(record);
    await _syncEngine.enqueueMutation(
      type: 'note.upsert',
      data: {
        'id': id,
        'lessonId': lessonId,
        'body': body.trim(),
        if (atSeconds != null) 'atSeconds': atSeconds,
      },
    );
  }

  Future<void> updateNote({
    required NoteModel note,
    required String newBody,
    int? atSeconds,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final record = {
      'id': note.id,
      'lessonId': note.lessonId,
      'body': newBody.trim(),
      'atSeconds': atSeconds ?? note.atSeconds,
      'rev': note.rev,
      'createdAt': note.createdAt.toIso8601String(),
      'updatedAt': now,
    };

    await _db.upsertNote(record);
    await _syncEngine.enqueueMutation(
      type: 'note.upsert',
      baseRev: note.rev,
      data: {
        'id': note.id,
        'lessonId': note.lessonId,
        'body': newBody.trim(),
        if ((atSeconds ?? note.atSeconds) != null)
          'atSeconds': atSeconds ?? note.atSeconds,
      },
    );
  }

  Future<void> deleteNote(NoteModel note) async {
    await _db.deleteNote(note.id);
    await _syncEngine.enqueueMutation(
      type: 'note.delete',
      baseRev: note.rev,
      data: {'id': note.id},
    );
  }
}
