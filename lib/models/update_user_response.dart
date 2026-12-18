import 'package:ama_legal_solutions/models/model_parsers.dart';

class UpdateUserResponse {
  final bool success;
  final String message;
  final Map<String, dynamic>? updated;

  UpdateUserResponse({
    required this.success,
    required this.message,
    this.updated,
  });

  factory UpdateUserResponse.fromJson(Map<String, dynamic> json) {
    return UpdateUserResponse(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      updated: ModelParsers.asMap(json['updated']),
    );
  }

  Map<String, dynamic> toJson() {
    return {'success': success, 'message': message, 'updated': updated};
  }
}
