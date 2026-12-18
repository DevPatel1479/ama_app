import 'dart:convert';

import 'package:ama_legal_solutions/models/model_parsers.dart';

class AnswerModel {
  final String content;
  final String answeredBy;
  final String role;
  final int timestamp;

  AnswerModel({
    required this.content,
    required this.answeredBy,
    required this.role,
    required this.timestamp,
  });

  factory AnswerModel.fromJson(Map<String, dynamic> json) {
    return AnswerModel(
      content: ModelParsers.asString(json['content']),
      answeredBy: ModelParsers.asString(
        json['answered_by'] ?? json['answeredBy'],
      ),
      role: ModelParsers.asString(json['role']),
      timestamp: ModelParsers.asEpochMillis(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() => {
    'content': content,
    'answered_by': answeredBy,
    'role': role,
    'timestamp': timestamp,
  };

  static AnswerModel fromJsonString(String jsonString) {
    final decoded = jsonDecode(jsonString);
    final map = ModelParsers.asMap(decoded) ?? const <String, dynamic>{};
    return AnswerModel.fromJson(map);
  }
}
