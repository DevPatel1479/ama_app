import 'package:ama_legal_solutions/models/leads_user_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';

class LeadsResponseModel {
  final bool success;
  final String message;
  final LeadUserModel? data; // typed model instead of dynamic

  LeadsResponseModel({required this.success, required this.message, this.data});

  factory LeadsResponseModel.fromJson(Map<String, dynamic> json) {
    final dataMap = ModelParsers.asMap(json['data']);
    return LeadsResponseModel(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      data: dataMap != null ? LeadUserModel.fromJson(dataMap) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {'success': success, 'message': message, 'data': data?.toJson()};
  }
}
