import 'package:flutter_test/flutter_test.dart';

import 'package:assessment_borno/core/network/models/base_response.dart';
import 'package:assessment_borno/features/auth/models/auth_models.dart';
import 'package:assessment_borno/features/courses/models/lms_models.dart';

void main() {
  test('BaseResponse parses LMS success envelope with PageMeta', () {
    final json = {
      'success': true,
      'data': [
        {
          'id': '00000000-0000-4000-8000-000000000001',
          'title': 'Flutter for Beginners',
          'description': 'Practical course',
          'category': 'Mobile',
          'level': 'beginner',
          'status': 'published',
          'thumbnailUrl': null,
          'instructorId': 'inst-1',
          'instructorName': 'Imran Instructor',
          'lessonCount': 4,
          'studentCount': 4,
          'price': 0,
          'ratingAverage': 5,
          'ratingCount': 1,
          'rev': 1,
          'createdAt': '2026-12-27T16:26:45.479Z',
          'updatedAt': '2026-12-27T17:26:45.480Z',
        }
      ],
      'meta': {
        'page': 1,
        'limit': 20,
        'total': 1,
        'totalPages': 1,
        'hasNext': false,
        'hasPrev': false,
      }
    };

    final parsed = BaseResponse<List<CourseModel>>.fromJson(
      json,
      (raw) => (raw as List)
          .map((e) => CourseModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

    expect(parsed.success, isTrue);
    expect(parsed.data?.length, 1);
    expect(parsed.data?.first.title, 'Flutter for Beginners');
    expect(parsed.meta?.total, 1);
  });

  test('BaseResponse parses LMS error envelope with validation details', () {
    final json = {
      'success': false,
      'error': {
        'code': 'VALIDATION_ERROR',
        'message': 'Validation failed',
        'details': [
          {'field': 'password', 'message': 'Must be at least 8 characters'}
        ],
        'requestId': 'req-123',
      }
    };

    final parsed = BaseResponse<void>.fromJson(json, (_) {});
    expect(parsed.success, isFalse);
    expect(parsed.error?.code, 'VALIDATION_ERROR');
    expect(
      parsed.combinedErrorMessage,
      contains('password: Must be at least 8 characters'),
    );
  });

  test('AuthResultModel parses login payload accurately', () {
    final result = AuthResultModel.fromJson({
      'user': {
        'id': 'u-1',
        'name': 'Sam Student',
        'email': 'student@lms.test',
        'role': 'student',
        'isActive': true,
        'createdAt': '2026-12-27T17:26:45.454Z',
        'updatedAt': '2026-12-27T17:26:45.454Z',
      },
      'accessToken': 'acc-123',
      'refreshToken': 'ref-456',
      'accessTokenExpiresAt': '2026-12-28T17:53:53.000Z',
      'sessionId': 'sess-1',
    });

    expect(result.user.email, 'student@lms.test');
    expect(result.accessToken, 'acc-123');
    expect(result.refreshToken, 'ref-456');
    expect(result.sessionId, 'sess-1');
  });
}
