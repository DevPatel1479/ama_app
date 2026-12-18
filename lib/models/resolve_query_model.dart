import 'package:ama_legal_solutions/models/model_parsers.dart';

class ResolveQueryModel {
  final bool success;
  final String message;
  final ResolveQueryData? data;

  ResolveQueryModel({required this.success, required this.message, this.data});

  factory ResolveQueryModel.fromJson(Map<String, dynamic> json) {
    final dataMap = ModelParsers.asMap(json['data']);
    return ResolveQueryModel(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      data: dataMap != null ? ResolveQueryData.fromJson(dataMap) : null,
    );
  }
}

class ResolveQueryData {
  final String queryId;
  final String? parentDocId;
  final String status;
  final int resolvedAt;
  final ResolvedBy resolvedBy;
  final String? remarks;

  ResolveQueryData({
    required this.queryId,
    this.parentDocId,
    required this.status,
    required this.resolvedAt,
    required this.resolvedBy,
    this.remarks,
  });

  factory ResolveQueryData.fromJson(Map<String, dynamic> json) {
    final resolvedByMap = ModelParsers.asMap(json['resolved_by']) ?? const {};
    return ResolveQueryData(
      queryId: ModelParsers.asString(json['queryId'] ?? json['id']),
      parentDocId: ModelParsers.asNullableString(json['parentDocId']),
      status: ModelParsers.asString(json['status'], 'pending'),
      resolvedAt: ModelParsers.asInt(json['resolved_at'] ?? json['resolvedAt']),
      resolvedBy: ResolvedBy.fromJson(resolvedByMap),
      remarks: ModelParsers.asNullableString(json['remarks']),
    );
  }
}

class ResolvedBy {
  final String role;
  final String? phone;
  final String? name;

  ResolvedBy({required this.role, this.phone, this.name});

  factory ResolvedBy.fromJson(Map<String, dynamic> json) {
    return ResolvedBy(
      role: ModelParsers.asString(json['role']),
      phone: ModelParsers.asNullableString(json['phone']),
      name: ModelParsers.asNullableString(json['name']),
    );
  }
}
