class ApiConstants {
  static const String baseDomain = 'https://jobs-task-api.bornocode.com';
  static const String baseUrl = '$baseDomain/api/v1';
  static const String webSocketUrl = 'wss://jobs-task-api.bornocode.com/ws';

  static Map<String, String> get defaultHeaders => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static Map<String, String> authHeaders(String token) => {
        ...defaultHeaders,
        'Authorization': 'Bearer $token',
      };

  static AuthEndpoints get auth => AuthEndpoints();
  static ProfileEndpoints get profile => ProfileEndpoints();
  static CourseEndpoints get courses => CourseEndpoints();
  static SyncEndpoints get sync => SyncEndpoints();
}

class AuthEndpoints {
  static const String _base = '/api/v1/auth';

  final String register = '$_base/register';
  final String login = '$_base/login';
  final String refresh = '$_base/refresh';
  final String logout = '$_base/logout';
  final String logoutAll = '$_base/logout-all';
  final String sessions = '$_base/sessions';
  String sessionById(String id) => '$_base/sessions/$id';
  final String forgotPassword = '$_base/forgot-password';
  final String resetPassword = '$_base/reset-password';
}

class ProfileEndpoints {
  static const String _base = '/api/v1/me';

  final String me = _base;
  final String password = '$_base/password';
}

class CourseEndpoints {
  static const String _base = '/api/v1';

  final String list = '$_base/courses';
  String detail(String id) => '$_base/courses/$id';
  String lessons(String id) => '$_base/courses/$id/lessons';
  String enroll(String id) => '$_base/courses/$id/enroll';
  String bookmark(String id) => '$_base/courses/$id/bookmark';
  String progress(String id) => '$_base/courses/$id/progress';
  String messages(String id) => '$_base/courses/$id/messages';
  String deleteMessage(String messageId) => '$_base/messages/$messageId';
  String lessonProgress(String lessonId) => '$_base/lessons/$lessonId/progress';
  String lessonPlayback(String lessonId) => '$_base/lessons/$lessonId/playback';
  final String myCourses = '$_base/me/courses';
  final String myBookmarks = '$_base/me/bookmarks';
  final String notes = '$_base/notes';
  String noteById(String id) => '$_base/notes/$id';
  final String notifications = '$_base/notifications';
  final String unreadCount = '$_base/notifications/unread-count';
  final String health = '$_base/health';
}

class SyncEndpoints {
  static const String _base = '/api/v1/sync';

  final String pull = '$_base/pull';
  final String push = '$_base/push';
}
