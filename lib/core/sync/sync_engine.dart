import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutx_core/core/debug_print.dart';
import 'package:get/get.dart';

import '../network/api_client.dart';
import '../network/constants/api_constants.dart';
import '../network/services/auth_storage_service.dart';
import '../network/services/connectivity_service.dart';
import '../storage/local_database.dart';
import '../utils/uuid_util.dart';
import 'sync_models.dart';

class SyncEngine extends GetxController {
  static SyncEngine get instance => Get.find<SyncEngine>();

  final ApiClient _apiClient;
  final LocalDatabase _db;
  final AuthStorageService _authStorage;
  final ConnectivityService _connectivity;

  SyncEngine({
    ApiClient? apiClient,
    LocalDatabase? db,
    AuthStorageService? authStorage,
    ConnectivityService? connectivity,
  })  : _apiClient = apiClient ?? ApiClient(),
        _db = db ?? LocalDatabase.instance,
        _authStorage = authStorage ?? AuthStorageService(),
        _connectivity = connectivity ?? ConnectivityService.instance;

  final RxBool isSyncing = false.obs;
  final RxBool isOnline = true.obs;
  final RxInt pendingCount = 0.obs;
  final RxInt conflictCount = 0.obs;
  final RxInt rejectedCount = 0.obs;
  final RxInt syncRevision = 0.obs;
  final Rx<DateTime?> lastSyncedAt = Rx<DateTime?>(null);
  final RxString lastSyncError = ''.obs;
  final RxList<OutboxMutation> outboxItems = <OutboxMutation>[].obs;

  Completer<bool>? _activeSync;
  StreamSubscription<bool>? _connSub;
  Timer? _debounceTimer;

  @override
  void onInit() {
    super.onInit();
    isOnline.value = _connectivity.isConnected;
    refreshStatsFromLocal();

    _connSub = _connectivity.connectivityStream.listen((connected) {
      isOnline.value = connected;
      if (connected) {
        syncNow();
      }
    });
  }

  @override
  void onClose() {
    _connSub?.cancel();
    _debounceTimer?.cancel();
    super.onClose();
  }

  void refreshStatsFromLocal() {
    if (!_db.isInitialized) return;
    final items = _db.getSyncOutbox().map(OutboxMutation.fromJson).toList();
    outboxItems.assignAll(items);
    pendingCount.value = items.where((m) => m.status == 'pending').length;
    conflictCount.value = items.where((m) => m.status == 'conflict').length;
    rejectedCount.value = items.where((m) => m.status == 'rejected').length;
    lastSyncedAt.value = _db.getLastSyncedAt();
    lastSyncError.value = _db.getLastSyncError() ?? '';
  }

  /// Queues a mutation locally first, then syncs immediately or after debounce.
  Future<void> enqueueMutation({
    required String type,
    required Map<String, dynamic> data,
    int? baseRev,
    Duration? debounce,
  }) async {
    // Coalesce pending progress.upsert for the same lessonId so rapid ticks
    // don't flood the queue.
    if (type == 'progress.upsert') {
      final lessonId = data['lessonId']?.toString();
      final existing = _db
          .getSyncOutbox()
          .map(OutboxMutation.fromJson)
          .where(
            (m) =>
                m.status == 'pending' &&
                m.type == 'progress.upsert' &&
                m.data['lessonId']?.toString() == lessonId,
          )
          .toList();
      for (final old in existing) {
        await _db.removeMutation(old.mutationId);
      }
    }

    final mutation = OutboxMutation(
      mutationId: UuidUtil.v4(),
      type: type,
      baseRev: baseRev,
      data: data,
      createdAt: DateTime.now().toUtc(),
    );

    await _db.enqueueMutation(mutation.toStorageJson());
    refreshStatsFromLocal();

    if (!_connectivity.isConnected) return;

    if (debounce != null) {
      _debounceTimer?.cancel();
      _debounceTimer = Timer(debounce, () => syncNow());
    } else {
      await syncNow();
    }
  }

  /// Runs push -> pull in a single-flight lock.
  Future<bool> syncNow({bool pushFirst = true}) async {
    if (_activeSync != null) {
      return _activeSync!.future;
    }
    if (!await _authStorage.isAuthenticated()) {
      return false;
    }
    if (!_connectivity.isConnected) {
      isOnline.value = false;
      refreshStatsFromLocal();
      return false;
    }

    final completer = Completer<bool>();
    _activeSync = completer;
    isSyncing.value = true;
    lastSyncError.value = '';
    await _db.setLastSyncError(null);

    var overallSuccess = true;

    try {
      if (pushFirst) {
        final pushed = await _pushOutbox();
        if (!pushed) overallSuccess = false;
      }

      final pulled = await _pullChanges();
      if (!pulled) overallSuccess = false;

      if (overallSuccess) {
        final now = DateTime.now().toUtc();
        await _db.setLastSyncedAt(now);
        lastSyncedAt.value = now;
      }
      syncRevision.value++;
    } catch (e) {
      overallSuccess = false;
      lastSyncError.value = e.toString();
      await _db.setLastSyncError(lastSyncError.value);
      DPrint.error('SyncEngine error: $e');
    } finally {
      isSyncing.value = false;
      refreshStatsFromLocal();
      completer.complete(overallSuccess);
      _activeSync = null;
    }

    return overallSuccess;
  }

  Future<bool> _pushOutbox() async {
    final pending = _db
        .getSyncOutbox()
        .map(OutboxMutation.fromJson)
        .where((m) => m.status == 'pending')
        .toList();

    if (pending.isEmpty) return true;

    // Server accepts up to 100 mutations per push call.
    const batchSize = 100;
    for (var i = 0; i < pending.length; i += batchSize) {
      final batch = pending.sublist(
        i,
        i + batchSize > pending.length ? pending.length : i + batchSize,
      );

      final result = await _apiClient.post<Map<String, dynamic>>(
        endpoint: ApiConstants.sync.push,
        data: {
          'mutations': batch.map((m) => m.toApiPayload()).toList(),
        },
        fromJsonT: (json) => json as Map<String, dynamic>,
      );

      final ok = await result.fold<Future<bool>>(
        (failure) async {
          lastSyncError.value = failure.message;
          await _db.setLastSyncError(failure.message);
          return false;
        },
        (success) async {
          final results = (success.data['results'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();

          for (final res in results) {
            final mutationId = res['mutationId']?.toString() ?? '';
            final status = res['status']?.toString() ?? '';
            final record = res['record'] is Map
                ? Map<String, dynamic>.from(res['record'] as Map)
                : null;
            final error = res['error'] is Map
                ? Map<String, dynamic>.from(res['error'] as Map)
                : null;

            final original = batch.firstWhereOrNull(
              (m) => m.mutationId == mutationId,
            );
            if (original == null) continue;

            if (status == 'applied') {
              await _db.removeMutation(mutationId);
              if (record != null) {
                await _applyMutationRecord(original.type, record);
              }
            } else if (status == 'conflict') {
              final updated = original.copyWith(
                status: 'conflict',
                errorCode: error?['code']?.toString() ?? 'REVISION_CONFLICT',
                errorMessage:
                    error?['message']?.toString() ?? 'Newer server version exists',
                conflictRecord: record,
              );
              await _db.updateMutation(updated.toStorageJson());
            } else {
              final updated = original.copyWith(
                status: 'rejected',
                errorCode: error?['code']?.toString() ?? 'REJECTED',
                errorMessage:
                    error?['message']?.toString() ?? 'Rejected by server',
              );
              await _db.updateMutation(updated.toStorageJson());
            }
          }
          return true;
        },
      );

      if (!ok) return false;
    }

    return true;
  }

  Future<void> _applyMutationRecord(
    String mutationType,
    Map<String, dynamic> record,
  ) async {
    if (mutationType.startsWith('note.')) {
      await _db.upsertNote(record);
    } else if (mutationType.startsWith('progress.')) {
      await _db.upsertProgress(record);
    } else if (mutationType.startsWith('enrollment.')) {
      await _db.upsertEnrollment(record);
    } else if (mutationType.startsWith('bookmark.')) {
      await _db.upsertBookmark(record);
    }
  }

  Future<bool> _pullChanges({bool allowResetOnInvalidCursor = true}) async {
    var cursor = _db.getSyncCursor();
    var hasMore = true;

    while (hasMore) {
      final activeCursor = cursor;
      final result = await _apiClient.get<Map<String, dynamic>>(
        endpoint: ApiConstants.sync.pull,
        queryParameters: {
          if (activeCursor != null && activeCursor.isNotEmpty)
            'cursor': activeCursor,
          'limit': 200,
        },
        fromJsonT: (json) => json as Map<String, dynamic>,
      );

      final stepOk = await result.fold<Future<bool>>(
        (failure) async {
          if (failure.errorCode == 'INVALID_CURSOR' &&
              allowResetOnInvalidCursor) {
            DPrint.warn('Invalid sync cursor -> resetting cursor from scratch');
            await _db.setSyncCursor(null);
            cursor = null;
            return _pullChanges(allowResetOnInvalidCursor: false);
          }
          lastSyncError.value = failure.message;
          await _db.setLastSyncError(failure.message);
          return false;
        },
        (success) async {
          final data = success.data;
          final rawChanges = (data['changes'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(SyncChange.fromJson)
              .toList();

          // Apply enrollments, bookmarks, progress, and notes first so we know
          // which courses are enrolled before storing course/lesson rows.
          final deferredContentChanges = <SyncChange>[];
          for (final change in rawChanges) {
            if (change.entity == 'course' || change.entity == 'lesson') {
              deferredContentChanges.add(change);
            } else {
              await _applySyncChange(change);
            }
          }
          for (final change in deferredContentChanges) {
            await _applySyncChange(change);
          }

          cursor = data['cursor']?.toString();
          hasMore = data['hasMore'] as bool? ?? false;
          await _db.setSyncCursor(cursor);
          return true;
        },
      );

      if (!stepOk) return false;
      if (kDebugMode) {
        DPrint.info('Sync pull page applied. hasMore=$hasMore');
      }
    }

    // Keep only enrolled courses and their lessons in the local database.
    await _db.pruneUnenrolledCoursesAndLessons();
    return true;
  }

  Future<void> _applySyncChange(SyncChange change) async {
    final record = change.record;
    switch (change.entity) {
      case 'course':
        if (change.op == 'delete') {
          await _db.deleteCourse(change.id);
          await _db.deleteLessonsForCourse(change.id);
        } else if (record != null && _db.isEnrolled(change.id)) {
          await _db.upsertCourse(record);
        }
        break;
      case 'lesson':
        if (change.op == 'delete') {
          await _db.deleteLesson(change.id);
        } else if (record != null) {
          final courseId = record['courseId']?.toString() ?? '';
          if (_db.isEnrolled(courseId)) {
            await _db.upsertLesson(record);
          }
        }
        break;
      case 'enrollment':
        if (change.op == 'delete') {
          await _db.deleteEnrollmentByIdOrCourse(change.id);
        } else if (record != null) {
          await _db.upsertEnrollment(record);
        }
        break;
      case 'progress':
        if (change.op == 'delete') {
          await _db.deleteProgressByIdOrLesson(change.id);
        } else if (record != null) {
          await _db.upsertProgress(record);
        }
        break;
      case 'note':
        if (change.op == 'delete') {
          await _db.deleteNote(change.id);
        } else if (record != null) {
          await _db.upsertNote(record);
        }
        break;
      case 'bookmark':
        if (change.op == 'delete') {
          await _db.deleteBookmarkByIdOrCourse(change.id);
        } else if (record != null) {
          await _db.upsertBookmark(record);
        }
        break;
    }
  }

  // -------------------- Conflict & Rejected Resolution --------------------

  Future<void> resolveConflictKeepServer(OutboxMutation mutation) async {
    if (mutation.conflictRecord != null) {
      await _applyMutationRecord(mutation.type, mutation.conflictRecord!);
    }
    await _db.removeMutation(mutation.mutationId);
    syncRevision.value++;
    refreshStatsFromLocal();
  }

  Future<void> resolveConflictUseLocal(OutboxMutation mutation) async {
    final serverRev = (mutation.conflictRecord?['rev'] as num?)?.toInt();
    await _db.removeMutation(mutation.mutationId);
    await enqueueMutation(
      type: mutation.type,
      baseRev: serverRev,
      data: mutation.data,
    );
  }

  Future<void> retryRejected(OutboxMutation mutation) async {
    final reset = mutation.copyWith(
      mutationId: UuidUtil.v4(),
      status: 'pending',
      errorCode: null,
      errorMessage: null,
    );
    await _db.removeMutation(mutation.mutationId);
    await _db.enqueueMutation(reset.toStorageJson());
    refreshStatsFromLocal();
    await syncNow();
  }

  Future<void> dismissMutation(String mutationId) async {
    await _db.removeMutation(mutationId);
    refreshStatsFromLocal();
  }
}
