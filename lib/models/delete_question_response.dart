import 'package:ama_legal_solutions/models/model_parsers.dart';

class DeleteQuestionResponse {
  final bool success;
  final String message;
  final String? questionId;

  DeleteQuestionResponse({
    required this.success,
    required this.message,
    this.questionId,
  });

  factory DeleteQuestionResponse.fromJson(Map<String, dynamic> json) {
    return DeleteQuestionResponse(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      questionId: ModelParsers.asNullableString(json['questionId']),
    );
  }
}
