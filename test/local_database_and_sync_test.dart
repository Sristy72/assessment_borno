import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:assessment_borno/core/storage/local_database.dart';
import 'package:assessment_borno/core/sync/sync_models.dart';
import 'package:assessment_borno/features/chat_screen/repositories/chat_repository.dart';

void main() {
  late Directory tempDir;
  final db = LocalDatabase.instance;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('borno_lms_test_');
    await db.init(customPath: tempDir.path);
  });

  tearDown(() async {
    await db.clearAllUserData();
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('LocalDatabase stores courses, lessons, progress, and clears on logout',
      () async {
    await db.upsertCourse({
      'id': 'c1',
      'title': 'Offline-First Flutter',
      'description': 'Learn sync',
      'category': 'Mobile',
      'level': 'intermediate',
      'status': 'published',
      'instructorId': 'i1',
      'instructorName': 'Imran',
      'lessonCount': 2,
      'studentCount': 10,
      'price': 0,
      'ratingCount': 0,
      'rev': 1,
      'createdAt': '2026-12-27T10:00:00Z',
      'updatedAt': '2026-12-27T10:00:00Z',
    });

    await db.upsertLesson({
      'id': 'l2',
      'courseId': 'c1',
      'title': 'Lesson 2',
      'type': 'article',
      'content': 'Body 2',
      'position': 2,
      'isPreview': false,
      'isLocked': false,
      'rev': 2,
      'createdAt': '2026-12-27T10:00:00Z',
      'updatedAt': '2026-12-27T10:00:00Z',
    });
    await db.upsertLesson({
      'id': 'l1',
      'courseId': 'c1',
      'title': 'Lesson 1',
      'type': 'article',
      'content': 'Body 1',
      'position': 1,
      'isPreview': true,
      'isLocked': false,
      'rev': 1,
      'createdAt': '2026-12-27T10:00:00Z',
      'updatedAt': '2026-12-27T10:00:00Z',
    });

    await db.setSyncCursor('cursor_abc');
    expect(db.getCourses().length, 1);
    final lessons = db.getLessonsForCourse('c1');
    expect(lessons.map((l) => l['id']).toList(), ['l1', 'l2']);
    expect(db.getSyncCursor(), 'cursor_abc');

    await db.clearAllUserData();
    expect(db.getCourses(), isEmpty);
    expect(db.getLessonsForCourse('c1'), isEmpty);
    expect(db.getSyncCursor(), isNull);
  });

  test('Sync outbox maintains FIFO order and conflict metadata', () async {
    final m1 = OutboxMutation(
      mutationId: 'm1',
      type: 'progress.upsert',
      data: {'lessonId': 'l1', 'positionSeconds': 25},
      createdAt: DateTime.parse('2026-12-28T10:00:00Z'),
    );
    final m2 = OutboxMutation(
      mutationId: 'm2',
      type: 'note.upsert',
      baseRev: 1,
      data: {'id': 'n1', 'lessonId': 'l1', 'body': 'Offline note'},
      createdAt: DateTime.parse('2026-12-28T10:01:00Z'),
    );

    await db.enqueueMutation(m2.toStorageJson());
    await db.enqueueMutation(m1.toStorageJson());

    final outbox = db.getSyncOutbox().map(OutboxMutation.fromJson).toList();
    expect(outbox.map((m) => m.mutationId).toList(), ['m1', 'm2']);

    await db.updateMutation(
      m2
          .copyWith(
            status: 'conflict',
            errorCode: 'REVISION_CONFLICT',
            conflictRecord: {'id': 'n1', 'rev': 3, 'body': 'Server note'},
          )
          .toStorageJson(),
    );
    final updated = db
        .getSyncOutbox()
        .map(OutboxMutation.fromJson)
        .firstWhere((m) => m.mutationId == 'm2');
    expect(updated.status, 'conflict');
    expect(updated.conflictRecord?['rev'], 3);
  });

  test('Chat cache deduplicates clientId and merges pending outbox', () async {
    final chatRepo = ChatRepository(db: db);

    await db.enqueueChatMessage({
      'id': 'client-1',
      'seq': 0,
      'clientId': 'client-1',
      'courseId': 'c1',
      'userId': 'u1',
      'userName': 'Sam',
      'body': 'Hello offline!',
      'createdAt': '2026-12-28T10:05:00Z',
      'isPending': true,
    });

    var messages = chatRepo.getLocalMessages('c1');
    expect(messages.length, 1);
    expect(messages.first.isPending, isTrue);

    // Server confirms same clientId with authoritative seq=42 and id='srv-1'
    await db.removeQueuedChatMessage('client-1');
    await db.upsertChatMessage('c1', {
      'id': 'srv-1',
      'seq': 42,
      'clientId': 'client-1',
      'courseId': 'c1',
      'userId': 'u1',
      'userName': 'Sam',
      'body': 'Hello offline!',
      'createdAt': '2026-12-28T10:05:01Z',
    });

    messages = chatRepo.getLocalMessages('c1');
    expect(messages.length, 1);
    expect(messages.first.isPending, isFalse);
    expect(messages.first.seq, 42);
    expect(chatRepo.getLastSeq('c1'), 42);
  });
}
