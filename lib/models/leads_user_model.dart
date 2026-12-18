import 'package:ama_legal_solutions/models/model_parsers.dart';

class LeadUserModel {
  final String? id;
  final String? name;
  final String? email;
  final String? phone;
  final String? role;
  final String? state;

  LeadUserModel({
    this.id,
    this.name,
    this.email,
    this.phone,
    this.role,
    this.state,
  });

  factory LeadUserModel.fromJson(Map<String, dynamic> json) {
    return LeadUserModel(
      id: ModelParsers.asNullableString(json['id']),
      name: ModelParsers.asNullableString(json['name']),
      email: ModelParsers.asNullableString(json['email']),
      phone: ModelParsers.asNullableString(json['phone']),
      role: ModelParsers.asNullableString(json['role']),
      state: ModelParsers.asNullableString(json['state']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "name": name,
      "email": email,
      "phone": phone,
      "role": role,
      "state": state,
    };
  }

  LeadUserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? role,
    String? state,
  }) {
    return LeadUserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      state: state ?? this.state,
    );
  }
}
