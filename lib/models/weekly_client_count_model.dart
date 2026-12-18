import 'package:ama_legal_solutions/models/model_parsers.dart';

class WeeklyClientCountModel {
  final bool success;
  final TotalClientsByWeek totalClientsByWeek;

  WeeklyClientCountModel({
    required this.success,
    required this.totalClientsByWeek,
  });

  factory WeeklyClientCountModel.fromJson(Map<String, dynamic> json) {
    return WeeklyClientCountModel(
      success: ModelParsers.asBool(json['success']),
      totalClientsByWeek: TotalClientsByWeek.fromJson(
        ModelParsers.asMap(json['total_clients_by_week']) ?? const {},
      ),
    );
  }
}

class TotalClientsByWeek {
  final int firstWeek;
  final int secondWeek;
  final int thirdWeek;
  final int fourthWeek;

  TotalClientsByWeek({
    required this.firstWeek,
    required this.secondWeek,
    required this.thirdWeek,
    required this.fourthWeek,
  });

  factory TotalClientsByWeek.fromJson(Map<String, dynamic> json) {
    return TotalClientsByWeek(
      firstWeek: ModelParsers.asInt(json['first_week']),
      secondWeek: ModelParsers.asInt(json['second_week']),
      thirdWeek: ModelParsers.asInt(json['third_week']),
      fourthWeek: ModelParsers.asInt(json['fourth_week']),
    );
  }

  Map<String, int> toJson() {
    return {
      'first_week': firstWeek,
      'second_week': secondWeek,
      'third_week': thirdWeek,
      'fourth_week': fourthWeek,
    };
  }
}
