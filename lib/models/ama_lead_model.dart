import 'package:ama_legal_solutions/models/model_parsers.dart';

class AmaLeadModel {
  final String id;
  final String address;
  final String assignedTo;
  final String assignedToId;
  final String assignedToRaw; // assigned_to
  final int date;
  final int debtRange;
  final String email;
  final int income;
  final DateTime? lastModified;
  final int mobile;
  final String name;
  final String originalCollection;
  final String originalId;
  final String query;
  final String source;
  final String sourceDatabase;
  final String status;
  final DateTime? syncedAt;
  final int syncedDate;

  AmaLeadModel({
    required this.id,
    required this.address,
    required this.assignedTo,
    required this.assignedToId,
    required this.assignedToRaw,
    required this.date,
    required this.debtRange,
    required this.email,
    required this.income,
    required this.lastModified,
    required this.mobile,
    required this.name,
    required this.originalCollection,
    required this.originalId,
    required this.query,
    required this.source,
    required this.sourceDatabase,
    required this.status,
    required this.syncedAt,
    required this.syncedDate,
  });

  factory AmaLeadModel.fromJson(Map<String, dynamic> json) {
    final mobileDigits = (json['mobile']?.toString() ?? '').replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    return AmaLeadModel(
      id: ModelParsers.asString(json['id']),
      address: ModelParsers.asString(json['address']),
      assignedTo: ModelParsers.asString(
        json['assignedTo'] ?? json['assigned_to'],
      ),
      assignedToId: ModelParsers.asString(
        json['assignedToId'] ?? json['assigned_to_id'],
      ),
      assignedToRaw: ModelParsers.asString(json['assigned_to']),
      date: ModelParsers.asInt(json['date']),
      debtRange: ModelParsers.asInt(json['debt_range']),
      email: ModelParsers.asString(json['email']),
      income: ModelParsers.asInt(json['income']),
      lastModified: ModelParsers.asDateTime(json['lastModified']),
      syncedAt: ModelParsers.asDateTime(json['synced_at']),
      mobile: int.tryParse(mobileDigits) ?? 0,
      name: ModelParsers.asString(json['name']),
      originalCollection: ModelParsers.asString(json['original_collection']),
      originalId: ModelParsers.asString(json['original_id']),
      query: ModelParsers.asString(json['query']),
      source: ModelParsers.asString(json['source']),
      sourceDatabase: ModelParsers.asString(json['source_database']),
      status: ModelParsers.asString(json['status']),
      syncedDate: ModelParsers.asInt(json['synced_date']),
    );
  }
}
