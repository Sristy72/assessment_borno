class CourseModel {
  final String id;
  final String title;
  final String description;
  final String category;
  final String level;
  final String status;
  final String? thumbnailUrl;
  final String instructorId;
  final String instructorName;
  final int lessonCount;
  final int studentCount;
  final int price;
  final double? ratingAverage;
  final int ratingCount;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CourseModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.level,
    required this.status,
    this.thumbnailUrl,
    required this.instructorId,
    required this.instructorName,
    required this.lessonCount,
    required this.studentCount,
    required this.price,
    this.ratingAverage,
    required this.ratingCount,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    return CourseModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? 'General',
      level: json['level']?.toString() ?? 'beginner',
      status: json['status']?.toString() ?? 'published',
      thumbnailUrl: json['thumbnailUrl'] as String?,
      instructorId: json['instructorId']?.toString() ?? '',
      instructorName: json['instructorName']?.toString() ?? 'Instructor',
      lessonCount: (json['lessonCount'] as num?)?.toInt() ?? 0,
      studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
      price: (json['price'] as num?)?.toInt() ?? 0,
      ratingAverage: (json['ratingAverage'] as num?)?.toDouble(),
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category,
        'level': level,
        'status': status,
        'thumbnailUrl': thumbnailUrl,
        'instructorId': instructorId,
        'instructorName': instructorName,
        'lessonCount': lessonCount,
        'studentCount': studentCount,
        'price': price,
        'ratingAverage': ratingAverage,
        'ratingCount': ratingCount,
        'rev': rev,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };
}

class LessonModel {
  final String id;
  final String courseId;
  final String title;
  final String type; // video | audio | article | pdf
  final String? content;
  final String? mediaId;
  final int? durationSeconds;
  final int position;
  final bool isPreview;
  final bool isLocked;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LessonModel({
    required this.id,
    required this.courseId,
    required this.title,
    required this.type,
    this.content,
    this.mediaId,
    this.durationSeconds,
    required this.position,
    required this.isPreview,
    required this.isLocked,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  factory LessonModel.fromJson(Map<String, dynamic> json) {
    return LessonModel(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? 'article',
      content: json['content'] as String?,
      mediaId: json['mediaId'] as String?,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      position: (json['position'] as num?)?.toInt() ?? 0,
      isPreview: json['isPreview'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseId': courseId,
        'title': title,
        'type': type,
        'content': content,
        'mediaId': mediaId,
        'durationSeconds': durationSeconds,
        'position': position,
        'isPreview': isPreview,
        'isLocked': isLocked,
        'rev': rev,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };
}

class ProgressModel {
  final String id;
  final String lessonId;
  final int positionSeconds;
  final String status; // in_progress | completed
  final int rev;
  final DateTime clientUpdatedAt;
  final DateTime updatedAt;

  const ProgressModel({
    required this.id,
    required this.lessonId,
    required this.positionSeconds,
    required this.status,
    required this.rev,
    required this.clientUpdatedAt,
    required this.updatedAt,
  });

  bool get isCompleted => status == 'completed';

  factory ProgressModel.fromJson(Map<String, dynamic> json) {
    return ProgressModel(
      id: json['id']?.toString() ?? '',
      lessonId: json['lessonId']?.toString() ?? '',
      positionSeconds: (json['positionSeconds'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'in_progress',
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      clientUpdatedAt:
          DateTime.tryParse(json['clientUpdatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lessonId': lessonId,
        'positionSeconds': positionSeconds,
        'status': status,
        'rev': rev,
        'clientUpdatedAt': clientUpdatedAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };
}

class NoteModel {
  final String id;
  final String lessonId;
  final String body;
  final int? atSeconds;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  const NoteModel({
    required this.id,
    required this.lessonId,
    required this.body,
    this.atSeconds,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  factory NoteModel.fromJson(Map<String, dynamic> json) {
    return NoteModel(
      id: json['id']?.toString() ?? '',
      lessonId: json['lessonId']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      atSeconds: (json['atSeconds'] as num?)?.toInt(),
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lessonId': lessonId,
        'body': body,
        'atSeconds': atSeconds,
        'rev': rev,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };
}
