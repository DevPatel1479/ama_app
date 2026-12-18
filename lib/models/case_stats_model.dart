import 'package:ama_legal_solutions/models/model_parsers.dart';

class CaseStatsModel {
  final String caseHandled;
  final String clientServed;
  final String yrExp;

  CaseStatsModel({
    required this.caseHandled,
    required this.clientServed,
    required this.yrExp,
  });

  factory CaseStatsModel.fromMap(Map<String, dynamic> map) {
    final caseHandled = ModelParsers.asString(map['case_handled']).trim();
    final clientServed = ModelParsers.asString(map['client_served']).trim();
    final yrExp = ModelParsers.asString(map['yr_exp']).trim();
    return CaseStatsModel(
      caseHandled: caseHandled.isNotEmpty ? caseHandled : '10k+',
      clientServed: clientServed.isNotEmpty ? clientServed : '5k+',
      yrExp: yrExp.isNotEmpty ? yrExp : '40+',
    );
  }
}
