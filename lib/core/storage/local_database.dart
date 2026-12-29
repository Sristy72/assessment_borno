import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';

/// User-scoped offline-first Hive database.
///
/// Stores normalized entities (courses, lessons, enrollments, bookmarks,
/// progress, notes, course chat messages), sync cursor metadata, and
/// persistent outbox queues for offline mutations and chat messages.
class LocalDatabase {
  static final LocalDatabase instance = LocalDatabase._internal();
  factory LocalDatabase() => instance;
  LocalDatabase._internal();

  static const String _metaBoxName = 'lms_meta_box';
  static const String _coursesBoxName = 'lms_courses_box';
  static const String _lessonsBoxName = 'lms_lessons_box';
  static const String _enrollmentsBoxName = 'lms_enrollments_box';
  static const String _bookmarksBoxName = 'lms_bookmarks_box';
  static const String _progressBoxName = 'lms_progress_box';
  static const String _notesBoxName = 'lms_notes_box';
  static const String _syncOutboxBoxName = 'lms_sync_outbox_box';
  static const String _chatMessagesBoxName = 'lms_chat_messages_box';
  static const String _chatOutboxBoxName = 'lms_chat_outbox_box';

  static const String _keyUserProfile = 'user_profile';
  static const String _keySyncCursor = 'sync_cursor';
  static const String _keyLastSyncedAt = 'last_synced_at';
  static const String _keyLastSyncError = 'last_sync_error';

  bool _initialized = false;

  late Box<String> _metaBox;
  late Box<String> _coursesBox;
  late Box<String> _lessonsBox;
  late Box<String> _enrollmentsBox;
  late Box<String> _bookmarksBox;
  late Box<String> _progressBox;
  late Box<String> _notesBox;
  late Box<String> _syncOutboxBox;
  late Box<String> _chatMessagesBox;
  late Box<String> _chatOutboxBox;

  bool get isInitialized => _initialized;

  Future<void> init({String? customPath}) async {
    if (_initialized) return;

    if (customPath != null) {
      Hive.init(customPath);
    } else {
      await Hive.initFlutter();
    }

    _metaBox = await Hive.openBox<String>(_metaBoxName);
    _coursesBox = await Hive.openBox<String>(_coursesBoxName);
    _lessonsBox = await Hive.openBox<String>(_lessonsBoxName);
    _enrollmentsBox = await Hive.openBox<String>(_enrollmentsBoxName);
    _bookmarksBox = await Hive.openBox<String>(_bookmarksBoxName);
    _progressBox = await Hive.openBox<String>(_progressBoxName);
    _notesBox = await Hive.openBox<String>(_notesBoxName);
    _syncOutboxBox = await Hive.openBox<String>(_syncOutboxBoxName);
    _chatMessagesBox = await Hive.openBox<String>(_chatMessagesBoxName);
    _chatOutboxBox = await Hive.openBox<String>(_chatOutboxBoxName);

    _initialized = true;
  }

  /// Clears all user-scoped data on logout so a new user never inherits
  /// another user's sync cursor, cached enrollments, notes, or outbox.
  Future<void> clearAllUserData() async {
    if (!_initialized) return;
    await Future.wait([
      _metaBox.clear(),
      _coursesBox.clear(),
      _lessonsBox.clear(),
      _enrollmentsBox.clear(),
      _bookmarksBox.clear(),
      _progressBox.clear(),
      _notesBox.clear(),
      _syncOutboxBox.clear(),
      _chatMessagesBox.clear(),
      _chatOutboxBox.clear(),
    ]);
  }

  // -------------------- Meta & Profile --------------------

  Future<void> saveUserProfile(Map<String, dynamic> userJson) async {
    await _metaBox.put(_keyUserProfile, jsonEncode(userJson));
  }

  Map<String, dynamic>? getUserProfile() {
    final raw = _metaBox.get(_keyUserProfile);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  String? getSyncCursor() => _metaBox.get(_keySyncCursor);

  Future<void> setSyncCursor(String? cursor) async {
    if (cursor == null || cursor.isEmpty) {
      await _metaBox.delete(_keySyncCursor);
    } else {
      await _metaBox.put(_keySyncCursor, cursor);
    }
  }

  DateTime? getLastSyncedAt() {
    final raw = _metaBox.get(_keyLastSyncedAt);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  Future<void> setLastSyncedAt(DateTime time) async {
    await _metaBox.put(_keyLastSyncedAt, time.toUtc().toIso8601String());
  }

  String? getLastSyncError() => _metaBox.get(_keyLastSyncError);

  Future<void> setLastSyncError(String? error) async {
    if (error == null || error.isEmpty) {
      await _metaBox.delete(_keyLastSyncError);
    } else {
      await _metaBox.put(_keyLastSyncError, error);
    }
  }

  // -------------------- Generic JSON Map Helpers --------------------

  List<Map<String, dynamic>> _readAll(Box<String> box) {
    return box.values
        .map((raw) => jsonDecode(raw) as Map<String, dynamic>)
        .toList();
  }

  Map<String, dynamic>? _readByKey(Box<String> box, String key) {
    final raw = box.get(key);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> _putByKey(
    Box<String> box,
    String key,
    Map<String, dynamic> value,
  ) async {
    await box.put(key, jsonEncode(value));
  }

  Future<void> _deleteByKey(Box<String> box, String key) async {
    await box.delete(key);
  }

  // -------------------- Courses --------------------

  List<Map<String, dynamic>> getCourses() => _readAll(_coursesBox);

  Map<String, dynamic>? getCourse(String courseId) =>
      _readByKey(_coursesBox, courseId);

  Future<void> upsertCourse(Map<String, dynamic> course) async {
    final id = course['id']?.toString();
    if (id != null) await _putByKey(_coursesBox, id, course);
  }

  Future<void> deleteCourse(String courseId) =>
      _deleteByKey(_coursesBox, courseId);

  // -------------------- Lessons --------------------

  List<Map<String, dynamic>> getAllLessons() => _readAll(_lessonsBox);

  List<Map<String, dynamic>> getLessonsForCourse(String courseId) {
    final list = getAllLessons()
        .where((l) => l['courseId']?.toString() == courseId)
        .toList();
    list.sort(
      (a, b) => ((a['position'] as num?) ?? 0).compareTo(
        (b['position'] as num?) ?? 0,
      ),
    );
    return list;
  }

  Map<String, dynamic>? getLesson(String lessonId) =>
      _readByKey(_lessonsBox, lessonId);

  Future<void> upsertLesson(Map<String, dynamic> lesson) async {
    final id = lesson['id']?.toString();
    if (id != null) await _putByKey(_lessonsBox, id, lesson);
  }

  Future<void> deleteLesson(String lessonId) =>
      _deleteByKey(_lessonsBox, lessonId);

  Future<void> deleteLessonsForCourse(String courseId) async {
    final keysToDelete = <dynamic>[];
    for (final entry in _lessonsBox.toMap().entries) {
      final map = jsonDecode(entry.value) as Map<String, dynamic>;
      if (map['courseId']?.toString() == courseId) {
        keysToDelete.add(entry.key);
      }
    }
    if (keysToDelete.isNotEmpty) {
      await _lessonsBox.deleteAll(keysToDelete);
    }
  }

  /// Removes any cached courses and lessons that are not currently enrolled.
  Future<void> pruneUnenrolledCoursesAndLessons() async {
    final enrolledIds = _enrollmentsBox.keys.map((k) => k.toString()).toSet();

    final courseKeysToDelete = _coursesBox.keys
        .where((k) => !enrolledIds.contains(k.toString()))
        .toList();
    if (courseKeysToDelete.isNotEmpty) {
      await _coursesBox.deleteAll(courseKeysToDelete);
    }

    final lessonKeysToDelete = <dynamic>[];
    for (final entry in _lessonsBox.toMap().entries) {
      final map = jsonDecode(entry.value) as Map<String, dynamic>;
      final courseId = map['courseId']?.toString() ?? '';
      if (!enrolledIds.contains(courseId)) {
        lessonKeysToDelete.add(entry.key);
      }
    }
    if (lessonKeysToDelete.isNotEmpty) {
      await _lessonsBox.deleteAll(lessonKeysToDelete);
    }
  }

  // -------------------- Enrollments (keyed by courseId) --------------------

  List<Map<String, dynamic>> getEnrollments() => _readAll(_enrollmentsBox);

  bool isEnrolled(String courseId) => _enrollmentsBox.containsKey(courseId);

  Map<String, dynamic>? getEnrollmentByCourse(String courseId) =>
      _readByKey(_enrollmentsBox, courseId);

  Future<void> upsertEnrollment(Map<String, dynamic> enrollment) async {
    final courseId = enrollment['courseId']?.toString();
    if (courseId != null) {
      await _putByKey(_enrollmentsBox, courseId, enrollment);
    }
  }

  Future<void> deleteEnrollmentByIdOrCourse(String idOrCourseId) async {
    if (_enrollmentsBox.containsKey(idOrCourseId)) {
      await _enrollmentsBox.delete(idOrCourseId);
      return;
    }
    String? matchedCourseKey;
    for (final entry in _enrollmentsBox.toMap().entries) {
      final map = jsonDecode(entry.value) as Map<String, dynamic>;
      if (map['id']?.toString() == idOrCourseId ||
          map['courseId']?.toString() == idOrCourseId) {
        matchedCourseKey = entry.key.toString();
        break;
      }
    }
    if (matchedCourseKey != null) {
      await _enrollmentsBox.delete(matchedCourseKey);
    }
  }

  // -------------------- Bookmarks (keyed by courseId) --------------------

  List<Map<String, dynamic>> getBookmarks() => _readAll(_bookmarksBox);

  bool isBookmarked(String courseId) => _bookmarksBox.containsKey(courseId);

  Future<void> upsertBookmark(Map<String, dynamic> bookmark) async {
    final courseId = bookmark['courseId']?.toString();
    if (courseId != null) {
      await _putByKey(_bookmarksBox, courseId, bookmark);
    }
  }

  Future<void> deleteBookmarkByIdOrCourse(String idOrCourseId) async {
    if (_bookmarksBox.containsKey(idOrCourseId)) {
      await _bookmarksBox.delete(idOrCourseId);
      return;
    }
    String? matchedCourseKey;
    for (final entry in _bookmarksBox.toMap().entries) {
      final map = jsonDecode(entry.value) as Map<String, dynamic>;
      if (map['id']?.toString() == idOrCourseId ||
          map['courseId']?.toString() == idOrCourseId) {
        matchedCourseKey = entry.key.toString();
        break;
      }
    }
    if (matchedCourseKey != null) {
      await _bookmarksBox.delete(matchedCourseKey);
    }
  }

  // -------------------- Progress (keyed by lessonId) --------------------

  List<Map<String, dynamic>> getAllProgress() => _readAll(_progressBox);

  Map<String, dynamic>? getProgressForLesson(String lessonId) =>
      _readByKey(_progressBox, lessonId);

  Future<void> upsertProgress(Map<String, dynamic> progress) async {
    final lessonId = progress['lessonId']?.toString();
    if (lessonId != null) {
      await _putByKey(_progressBox, lessonId, progress);
    }
  }

  Future<void> deleteProgressByIdOrLesson(String idOrLessonId) async {
    if (_progressBox.containsKey(idOrLessonId)) {
      await _progressBox.delete(idOrLessonId);
      return;
    }
    for (final entry in _progressBox.toMap().entries) {
      final map = jsonDecode(entry.value) as Map<String, dynamic>;
      if (map['id']?.toString() == idOrLessonId) {
        await _progressBox.delete(entry.key);
        break;
      }
    }
  }

  // -------------------- Notes (keyed by noteId) --------------------

  List<Map<String, dynamic>> getAllNotes() => _readAll(_notesBox);

  List<Map<String, dynamic>> getNotesForLesson(String lessonId) {
    final list = getAllNotes()
        .where((n) => n['lessonId']?.toString() == lessonId)
        .toList();
    list.sort(
      (a, b) => (b['updatedAt']?.toString() ?? '').compareTo(
        a['updatedAt']?.toString() ?? '',
      ),
    );
    return list;
  }

  Map<String, dynamic>? getNote(String noteId) => _readByKey(_notesBox, noteId);

  Future<void> upsertNote(Map<String, dynamic> note) async {
    final id = note['id']?.toString();
    if (id != null) await _putByKey(_notesBox, id, note);
  }

  Future<void> deleteNote(String noteId) => _deleteByKey(_notesBox, noteId);

  // -------------------- Sync Outbox Queue --------------------

  List<Map<String, dynamic>> getSyncOutbox() {
    final items = _readAll(_syncOutboxBox);
    items.sort(
      (a, b) => (a['createdAt']?.toString() ?? '').compareTo(
        b['createdAt']?.toString() ?? '',
      ),
    );
    return items;
  }

  Future<void> enqueueMutation(Map<String, dynamic> mutation) async {
    final id = mutation['mutationId']?.toString();
    if (id != null) await _putByKey(_syncOutboxBox, id, mutation);
  }

  Future<void> updateMutation(Map<String, dynamic> mutation) async {
    final id = mutation['mutationId']?.toString();
    if (id != null) await _putByKey(_syncOutboxBox, id, mutation);
  }

  Future<void> removeMutation(String mutationId) =>
      _deleteByKey(_syncOutboxBox, mutationId);

  // -------------------- Chat Messages & Outbox --------------------

  List<Map<String, dynamic>> getChatMessages(String courseId) {
    final raw = _chatMessagesBox.get(courseId);
    if (raw == null) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded.whereType<Map<String, dynamic>>().toList();
    list.sort((a, b) => ((a['seq'] as num?) ?? 0).compareTo((b['seq'] as num?) ?? 0));
    return list;
  }

  Future<void> saveChatMessages(
    String courseId,
    List<Map<String, dynamic>> messages,
  ) async {
    final byKey = <String, Map<String, dynamic>>{};
    for (final msg in messages) {
      final key = msg['id']?.toString() ?? msg['clientId']?.toString() ?? '';
      if (key.isNotEmpty) byKey[key] = msg;
    }
    final sorted = byKey.values.toList()
      ..sort(
        (a, b) => ((a['seq'] as num?) ?? 0).compareTo((b['seq'] as num?) ?? 0),
      );
    await _chatMessagesBox.put(courseId, jsonEncode(sorted));
  }

  Future<void> upsertChatMessage(
    String courseId,
    Map<String, dynamic> message,
  ) async {
    final existing = getChatMessages(courseId);
    final msgId = message['id']?.toString();
    final clientId = message['clientId']?.toString();
    final idx = existing.indexWhere(
      (m) =>
          (msgId != null && m['id']?.toString() == msgId) ||
          (clientId != null && m['clientId']?.toString() == clientId),
    );
    if (idx >= 0) {
      existing[idx] = message;
    } else {
      existing.add(message);
    }
    await saveChatMessages(courseId, existing);
  }

  Future<void> deleteChatMessage(String courseId, String messageId) async {
    final existing = getChatMessages(courseId)
      ..removeWhere((m) => m['id']?.toString() == messageId);
    await saveChatMessages(courseId, existing);
  }

  int getLastChatSeq(String courseId) {
    final msgs = getChatMessages(courseId);
    var maxSeq = 0;
    for (final m in msgs) {
      final seq = (m['seq'] as num?)?.toInt() ?? 0;
      if (seq > maxSeq) maxSeq = seq;
    }
    return maxSeq;
  }

  List<Map<String, dynamic>> getChatOutbox({String? courseId}) {
    final all = _readAll(_chatOutboxBox);
    final filtered = courseId == null
        ? all
        : all.where((m) => m['courseId']?.toString() == courseId).toList();
    filtered.sort(
      (a, b) => (a['createdAt']?.toString() ?? '').compareTo(
        b['createdAt']?.toString() ?? '',
      ),
    );
    return filtered;
  }

  Future<void> enqueueChatMessage(Map<String, dynamic> pendingMsg) async {
    final clientId = pendingMsg['clientId']?.toString();
    if (clientId != null) {
      await _putByKey(_chatOutboxBox, clientId, pendingMsg);
    }
  }

  Future<void> removeQueuedChatMessage(String clientId) =>
      _deleteByKey(_chatOutboxBox, clientId);

  /// Diagnostics summary for UI.
  Map<String, int> getStorageStats() {
    return {
      'courses': _coursesBox.length,
      'lessons': _lessonsBox.length,
      'enrollments': _enrollmentsBox.length,
      'bookmarks': _bookmarksBox.length,
      'progress': _progressBox.length,
      'notes': _notesBox.length,
      'pendingMutations': _syncOutboxBox.length,
      'pendingMessages': _chatOutboxBox.length,
    };
  }
}
