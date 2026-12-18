// lib/models/notifcation_history_model.dart
import 'package:ama_legal_solutions/models/model_parsers.dart';

class NotificationHistoryModel {
  final String id;
  final String title;
  final String body;
  final int timestamp;
  final String? sentBy;
  final List<dynamic> topics;

  NotificationHistoryModel({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    this.sentBy,
    this.topics = const [],
  });

  factory NotificationHistoryModel.fromJson(Map<String, dynamic> json) {
    return NotificationHistoryModel(
      id: ModelParsers.asString(json['id']),
      title: ModelParsers.asString(json['n_title'] ?? json['title']),
      body: ModelParsers.asString(json['n_body'] ?? json['body']),
      timestamp: ModelParsers.asInt(json['timestamp']),
      sentBy: ModelParsers.asNullableString(json['sent_by']),
      topics: json['topics'] is List
          ? List<dynamic>.from(json['topics'] as List)
          : const [],
    );
  }
}
