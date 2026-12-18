import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LegacyModel {
  final String title;
  final String subtitle;
  final String description;
  final String imgUrl;

  LegacyModel({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.imgUrl,
  });

  factory LegacyModel.fromDoc(dynamic doc) {
    final Map<String, dynamic> data;
    if (doc is DocumentSnapshot) {
      data = ModelParsers.asMap(doc.data()) ?? const {};
    } else if (doc is Map) {
      data = ModelParsers.asMap(doc) ?? const {};
    } else {
      data = const {};
    }
    return LegacyModel(
      title: ModelParsers.asString(data['title']),
      subtitle: ModelParsers.asString(data['subtitle']),
      description: ModelParsers.asString(data['description']),
      imgUrl: ModelParsers.asString(data['img_url']),
    );
  }
}
