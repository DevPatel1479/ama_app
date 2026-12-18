// lib/models/question_model.dart

import 'package:ama_legal_solutions/models/model_parsers.dart';

class Question {
  final String id;
  final String userId;
  final String userName;
  final String userRole;
  final String phone;
  final String? profileImgUrl;
  final String? selectedService;
  final String content;
  final int timestamp; // milliseconds since epoch
  final int commentsCount;
  final Answer? answer;

  Question({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.phone,
    this.profileImgUrl,
    this.selectedService,
    required this.content,
    required this.timestamp,
    this.commentsCount = 0,
    this.answer,
  });

  /// Tolerant factory that accepts Map with different timestamp shapes:
  /// - Firestore Timestamp or `{_seconds, _nanoseconds}` map
  /// - int/double seconds OR milliseconds
  /// - string numeric or ISO date
  factory Question.fromJson(Map<String, dynamic> json) {
    final ts = _parseTimestamp(json['timestamp']);
    final answerMap = ModelParsers.asMap(json['answer']);
    return Question(
      id: ModelParsers.asString(json['id']),
      userId: ModelParsers.asString(json['userId']),
      userName: ModelParsers.asString(json['userName']),
      userRole: ModelParsers.asString(json['userRole']),
      phone: ModelParsers.asString(json['phone']),
      profileImgUrl: ModelParsers.asNullableString(json['profileImgUrl']),
      selectedService: ModelParsers.asNullableString(
        json['selected_service'] ?? json['selectedService'],
      ),
      content: ModelParsers.asString(json['content']),
      timestamp: ts,
      commentsCount: ModelParsers.asInt(json['commentsCount']),
      answer: answerMap != null ? Answer.fromJson(answerMap) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'userRole': userRole,
      'phone': phone,
      'profileImgUrl': profileImgUrl,
      if (selectedService != null) 'selected_service': selectedService,
      'content': content,
      'timestamp': timestamp,
      'commentsCount': commentsCount,
      'answer': answer?.toJson(),
    };
  }

  /// CopyWith lets provider update only the answer (or any other field)
  Question copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userRole,
    String? phone,
    String? profileImgUrl,
    String? selectedService,
    String? content,
    int? timestamp,
    int? commentsCount,
    Answer? answer,
  }) {
    return Question(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userRole: userRole ?? this.userRole,
      phone: phone ?? this.phone,
      profileImgUrl: profileImgUrl ?? this.profileImgUrl,
      selectedService: selectedService ?? this.selectedService,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      commentsCount: commentsCount ?? this.commentsCount,
      answer: answer ?? this.answer,
    );
  }

  @override
  String toString() {
    final runes = content.runes.take(30);
    return 'Question(id: $id, userName: $userName, content: ${String.fromCharCodes(runes)})';
  }

  /// Helper: normalize timestamp into milliseconds since epoch
  static int _parseTimestamp(dynamic ts) => ModelParsers.asEpochMillis(ts);
}

class Answer {
  final String content;
  final String answeredBy;
  final String role;
  final int timestamp; // ms since epoch

  Answer({
    required this.content,
    required this.answeredBy,
    required this.role,
    required this.timestamp,
  });

  factory Answer.fromJson(Map<String, dynamic> json) {
    // some backends use 'answered_by' others 'answeredBy'
    final answeredByVal = json['answered_by'] ?? json['answeredBy'] ?? '';
    final roleVal = json['role'] ?? '';
    final contentVal = json['content'] ?? '';
    final ts = Question._parseTimestamp(json['timestamp']);

    return Answer(
      content: contentVal.toString(),
      answeredBy: answeredByVal.toString(),
      role: roleVal.toString(),
      timestamp: ts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'content': content,
      'answered_by': answeredBy,
      'role': role,
      'timestamp': timestamp,
    };
  }

  Answer copyWith({
    String? content,
    String? answeredBy,
    String? role,
    int? timestamp,
  }) {
    return Answer(
      content: content ?? this.content,
      answeredBy: answeredBy ?? this.answeredBy,
      role: role ?? this.role,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
