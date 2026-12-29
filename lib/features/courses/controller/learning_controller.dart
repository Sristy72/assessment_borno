import 'package:get/get.dart';

import '../../../core/network/services/connectivity_service.dart';
import '../../../core/sync/sync_engine.dart';
import '../models/lms_models.dart';
import '../repositories/learning_repository.dart';

class LearningController extends GetxController {
  final LearningRepository _repo;
  final SyncEngine _syncEngine;

  LearningController({
    LearningRepository? repo,
    SyncEngine? syncEngine,
  })  : _repo = repo ?? LearningRepository(),
        _syncEngine = syncEngine ?? SyncEngine.instance;

  final RxList<CourseModel> courses = <CourseModel>[].obs;
  final Map<String, List<LessonModel>> _sessionLessonsCache = {};
  final RxString searchQuery = ''.obs;
  final RxString selectedCategory = 'All'.obs;
  final RxString selectedLevel = 'All'.obs;
  final RxBool isRefreshing = false.obs;
  final RxInt localDataRevision = 0.obs;

  Worker? _syncWorker;

  @override
  void onInit() {
    super.onInit();
    loadFromLocal();
    _syncWorker = ever<int>(_syncEngine.syncRevision, (_) {
      loadFromLocal();
    });
  }

  @override
  void onClose() {
    _syncWorker?.dispose();
    super.onClose();
  }

  void loadFromLocal() {
    final enrolledLocal = _repo.getLocalCourses();
    if (courses.isEmpty) {
      courses.assignAll(enrolledLocal);
    } else {
      // Preserve in-memory catalog while keeping enrolled course data fresh.
      final byId = <String, CourseModel>{
        for (final c in courses) c.id: c,
        for (final c in enrolledLocal) c.id: c,
      };
      final merged = byId.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      courses.assignAll(merged);
    }
    localDataRevision.value++;
  }

  Future<void> refreshAll() async {
    isRefreshing.value = true;
    try {
      if (ConnectivityService.instance.isConnected) {
        await _syncEngine.syncNow();
        final fetched = await _repo.fetchCatalogCoursesFromApi();
        if (fetched.isNotEmpty) {
          courses.assignAll(fetched);
        }
      } else {
        courses.assignAll(_repo.getLocalCourses());
      }
      localDataRevision.value++;
    } finally {
      isRefreshing.value = false;
    }
  }

  List<String> get categories {
    final set = <String>{'All'};
    for (final c in courses) {
      if (c.category.isNotEmpty) set.add(c.category);
    }
    return set.toList();
  }

  List<CourseModel> get filteredCourses {
    final q = searchQuery.value.trim().toLowerCase();
    return courses.where((c) {
      if (selectedCategory.value != 'All' &&
          c.category != selectedCategory.value) {
        return false;
      }
      if (selectedLevel.value != 'All' &&
          c.level.toLowerCase() != selectedLevel.value.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = c.title.toLowerCase().contains(q) ||
            c.description.toLowerCase().contains(q) ||
            c.instructorName.toLowerCase().contains(q) ||
            c.category.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  List<CourseModel> get enrolledCourses =>
      courses.where((c) => _repo.isEnrolled(c.id)).toList();

  List<CourseModel> get bookmarkedCourses =>
      courses.where((c) => _repo.isBookmarked(c.id)).toList();

  bool isEnrolled(String courseId) => _repo.isEnrolled(courseId);
  bool isBookmarked(String courseId) => _repo.isBookmarked(courseId);
  int completionPercent(String courseId) =>
      _repo.getCourseCompletionPercent(courseId);
  int completedLessonsCount(String courseId) =>
      _repo.getCompletedLessonCount(courseId);

  List<LessonModel> getLessons(String courseId) {
    final local = _repo.getLocalLessons(courseId);
    if (local.isNotEmpty) return local;
    return _sessionLessonsCache[courseId] ?? const [];
  }

  Future<List<LessonModel>> loadLessons(String courseId) async {
    final local = _repo.getLocalLessons(courseId);
    if (ConnectivityService.instance.isConnected) {
      final updated = await _repo.fetchLessons(courseId);
      if (!_repo.isEnrolled(courseId)) {
        _sessionLessonsCache[courseId] = updated;
      }
      localDataRevision.value++;
      return updated;
    }
    return local.isNotEmpty
        ? local
        : (_sessionLessonsCache[courseId] ?? const []);
  }

  ProgressModel? getLessonProgress(String lessonId) =>
      _repo.getLocalProgress(lessonId);

  List<NoteModel> getLessonNotes(String lessonId) =>
      _repo.getLocalNotesForLesson(lessonId);

  Future<void> toggleEnrollment(String courseId) async {
    final course = courses.firstWhereOrNull((c) => c.id == courseId);
    await _repo.toggleEnrollment(courseId, course: course);
    loadFromLocal();
  }

  Future<void> toggleBookmark(String courseId) async {
    await _repo.toggleBookmark(courseId);
    loadFromLocal();
  }

  Future<void> saveProgress({
    required String lessonId,
    required int positionSeconds,
    required bool completed,
    bool immediateSync = false,
  }) async {
    await _repo.saveLessonProgress(
      lessonId: lessonId,
      positionSeconds: positionSeconds,
      completed: completed,
      immediateSync: immediateSync,
    );
    localDataRevision.value++;
  }

  Future<void> addNote({
    required String lessonId,
    required String body,
    int? atSeconds,
  }) async {
    await _repo.createNote(
      lessonId: lessonId,
      body: body,
      atSeconds: atSeconds,
    );
    localDataRevision.value++;
  }

  Future<void> editNote({
    required NoteModel note,
    required String body,
  }) async {
    await _repo.updateNote(note: note, newBody: body);
    localDataRevision.value++;
  }

  Future<void> removeNote(NoteModel note) async {
    await _repo.deleteNote(note);
    localDataRevision.value++;
  }

  Future<String?> getPlaybackUrl(String lessonId) async {
    if (!ConnectivityService.instance.isConnected) return null;
    final res = await _repo.fetchLessonPlayback(lessonId);
    return res.fold((_) => null, (success) {
      return success.data['url']?.toString() ??
          success.data['hlsUrl']?.toString() ??
          success.data['streamUrl']?.toString();
    });
  }
}
