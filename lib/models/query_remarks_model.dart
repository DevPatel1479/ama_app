import 'package:ama_legal_solutions/models/model_parsers.dart';

class QueryRemarksResponse {
  final bool success;
  final String message;
  final Data? data;

  QueryRemarksResponse({
    required this.success,
    required this.message,
    this.data,
  });

  factory QueryRemarksResponse.fromJson(Map<String, dynamic> json) {
    final dataMap = ModelParsers.asMap(json['data']);
    return QueryRemarksResponse(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      data: dataMap != null ? Data.fromJson(dataMap) : null,
    );
  }
}

class Data {
  final String queryId;
  final String parentDocId;
  final String remarks;

  Data({
    required this.queryId,
    required this.parentDocId,
    required this.remarks,
  });

  factory Data.fromJson(Map<String, dynamic> json) {
    return Data(
      queryId: ModelParsers.asString(json['queryId']),
      parentDocId: ModelParsers.asString(json['parentDocId']),
      remarks: ModelParsers.asString(json['remarks']),
    );
  }
}
