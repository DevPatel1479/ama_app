import 'dart:convert';

import 'package:ama_legal_solutions/models/model_parsers.dart';

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final int timestamp;
  final String? sentBy;
  final List<String>? topics;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    this.sentBy,
    this.topics,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map) {
    return NotificationModel(
      id: ModelParsers.asString(map['id']),
      title: ModelParsers.asString(map['title']),
      body: ModelParsers.asString(map['body']),
      timestamp: ModelParsers.asInt(map['timestamp']),
      sentBy: ModelParsers.asNullableString(map['sent_by']),
      topics: ModelParsers.asStringList(map['topics']),
    );
  }

  static List<NotificationModel> fromJsonList(String jsonStr) {
    try {
      final decoded = json.decode(jsonStr);
      final map = ModelParsers.asMap(decoded);
      if (map == null) return [];
      return ModelParsers.asMapList(
        map['data'],
      ).map(NotificationModel.fromMap).toList();
    } catch (_) {
      return [];
    }
  }
}
