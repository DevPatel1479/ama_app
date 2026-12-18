// models/comment_model.dart
import 'package:ama_legal_solutions/models/model_parsers.dart';

class Comment {
  final String id;
  final String commentedBy;
  final String? userRole;
  final String? phone;
  final String? profileImgUrl;
  final String content;
  final int? commentsCount;
  final int timestamp;

  Comment({
    required this.id,
    required this.commentedBy,
    this.userRole,
    this.commentsCount,
    this.phone,
    this.profileImgUrl,
    required this.content,
    required this.timestamp,
  });

  factory Comment.fromMap(Map<String, dynamic> map) {
    return Comment(
      id: ModelParsers.asString(map['id']),
      commentedBy: ModelParsers.asString(map['commentedBy']),
      userRole: ModelParsers.asNullableString(map['userRole']),
      phone: ModelParsers.asNullableString(map['phone']),
      commentsCount: ModelParsers.asNullableInt(map['commentsCount']),
      profileImgUrl: ModelParsers.asNullableString(map['profileImgUrl']),
      content: ModelParsers.asString(map['content']),
      timestamp: ModelParsers.asEpochMillis(map['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'commentedBy': commentedBy,
      'userRole': userRole,
      'phone': phone,
      'profileImgUrl': profileImgUrl,
      'content': content,
      'commentsCount': commentsCount,
      'timestamp': timestamp,
    };
  }
}
