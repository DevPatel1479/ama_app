import 'package:ama_legal_solutions/models/model_parsers.dart';

class TeamMember {
  final String id;
  final String name;
  final String position;
  final String image;

  TeamMember({
    required this.id,
    required this.name,
    required this.position,
    required this.image,
  });

  factory TeamMember.fromJson(Map<String, dynamic> json) {
    return TeamMember(
      id: ModelParsers.asString(json['id']),
      name: ModelParsers.asString(json['name']),
      position: ModelParsers.asString(json['position']),
      image: ModelParsers.asString(json['image']),
    );
  }
}

class TeamResponse {
  final bool success;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final List<TeamMember> data;

  TeamResponse({
    required this.success,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    required this.data,
  });

  factory TeamResponse.fromJson(Map<String, dynamic> json) {
    return TeamResponse(
      success: ModelParsers.asBool(json['success']),
      page: ModelParsers.asInt(json['page'], 1),
      limit: ModelParsers.asInt(json['limit'], 10),
      total: ModelParsers.asInt(json['total']),
      totalPages: ModelParsers.asInt(json['totalPages'], 1),
      data: ModelParsers.asMapList(
        json['data'],
      ).map(TeamMember.fromJson).toList(),
    );
  }
}
