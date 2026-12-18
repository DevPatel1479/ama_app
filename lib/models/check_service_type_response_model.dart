// models/check_service_type_response_model.dart
import 'package:ama_legal_solutions/models/model_parsers.dart';

class CheckServiceTypeResponseModel {
  final bool success;
  final String message;
  final bool isLoanSettlement;
  final String serviceType;

  CheckServiceTypeResponseModel({
    required this.success,
    required this.message,
    required this.isLoanSettlement,
    required this.serviceType,
  });

  factory CheckServiceTypeResponseModel.fromJson(Map<String, dynamic> json) {
    return CheckServiceTypeResponseModel(
      success: ModelParsers.asBool(json['success']),
      message: ModelParsers.asString(json['message']),
      isLoanSettlement: ModelParsers.asBool(json['isLoanSettlement']),
      serviceType: ModelParsers.asString(json['serviceType']),
    );
  }
}
