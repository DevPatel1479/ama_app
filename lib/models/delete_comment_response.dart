import 'package:ama_legal_solutions/models/model_parsers.dart';

class DeleteCommentResponse {
  final bool success;
  final String message;
  final String? commentId;

  DeleteCommentResponse({
    required this.success,
    required this.message,
    this.commentId,
  });

  factory DeleteCommentResponse.fromJson(Map<String, dynamic> json) {
    return DeleteCommentResponse(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      commentId: ModelParsers.asNullableString(json['commentId']),
    );
  }
}
