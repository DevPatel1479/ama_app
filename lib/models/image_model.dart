import 'package:ama_legal_solutions/models/model_parsers.dart';

class ImageModel {
  final String url;
  final int priority;

  ImageModel({required this.url, required this.priority});

  factory ImageModel.fromJson(Map<String, dynamic> json) {
    return ImageModel(
      url: ModelParsers.asString(json['url']),
      priority: ModelParsers.asInt(json['priority']),
    );
  }
}
