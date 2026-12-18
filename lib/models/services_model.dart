import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ServiceModel {
  final String id;
  final String title;
  final String preview;
  final String description;
  final int order;
  final bool isActive;

  ServiceModel({
    required this.id,
    required this.title,
    required this.preview,
    required this.description,
    required this.order,
    required this.isActive,
  });

  factory ServiceModel.fromDoc(DocumentSnapshot doc) {
    final data = ModelParsers.asMap(doc.data()) ?? const <String, dynamic>{};
    return ServiceModel(
      id: doc.id,
      title: ModelParsers.asString(data['title']),
      preview: ModelParsers.asString(data['preview']),
      description: ModelParsers.asString(data['description']),
      order: ModelParsers.asInt(data['order']),
      isActive: ModelParsers.asBool(data['isActive'], true),
    );
  }
}
