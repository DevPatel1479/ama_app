import 'package:ama_legal_solutions/models/model_parsers.dart';

class RemarkItem {
  final int index;
  final String remarks;
  final int createdAt;

  RemarkItem({
    required this.index,
    required this.remarks,
    required this.createdAt,
  });

  factory RemarkItem.fromJson(Map<String, dynamic> json) {
    return RemarkItem(
      index: ModelParsers.asInt(json['index']),
      remarks: ModelParsers.asString(json['remarks']),
      createdAt: ModelParsers.asEpochMillis(json['createdAt']),
    );
  }
}

class RemarkResponse {
  final bool success;
  final String message;
  final List<RemarkItem> data;

  RemarkResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory RemarkResponse.fromJson(Map<String, dynamic> json) {
    return RemarkResponse(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      data: ModelParsers.asMapList(
        json['data'],
      ).map(RemarkItem.fromJson).toList(),
    );
  }
}
