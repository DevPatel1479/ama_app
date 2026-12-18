import 'package:ama_legal_solutions/models/model_parsers.dart';

class BillcutLead {
  final String id;
  final String? address;
  final String? assignedToId;
  final String? assignedTo;
  final String? category;
  final int? date; // stored as number (ms)
  final String? debtRange;
  final String? email;
  final String? income;
  final String? mobile;
  final String? name;
  final String? salesNotes;
  final DateTime? lastModified;
  final DateTime? syncedDate;

  BillcutLead({
    required this.id,
    this.address,
    this.assignedToId,
    this.assignedTo,
    this.category,
    this.date,
    this.debtRange,
    this.email,
    this.income,
    this.mobile,
    this.name,
    this.salesNotes,
    this.lastModified,
    this.syncedDate,
  });

  factory BillcutLead.fromFirestore(Map<String, dynamic> json) {
    return BillcutLead(
      id: ModelParsers.asString(json['id']),
      address: ModelParsers.asNullableString(json['address']),
      assignedToId: ModelParsers.asNullableString(json['assignedToId']),
      assignedTo: ModelParsers.asNullableString(json['assigned_to']),
      category: ModelParsers.asNullableString(json['category']),
      date: ModelParsers.asNullableInt(json['date']),
      debtRange: ModelParsers.asNullableString(json['debt_range']),
      email: ModelParsers.asNullableString(json['email']),
      income: ModelParsers.asNullableString(json['income']),
      mobile: ModelParsers.asNullableString(json['mobile']),
      name: ModelParsers.asNullableString(json['name']),
      salesNotes: ModelParsers.asNullableString(json['sales_notes']),
      lastModified: ModelParsers.asDateTime(json['lastModified']),
      syncedDate: ModelParsers.asDateTime(json['synced_date']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'address': address,
      'assignedToId': assignedToId,
      'assigned_to': assignedTo,
      'category': category,
      'date': date,
      'debt_range': debtRange,
      'email': email,
      'income': income,
      'mobile': mobile,
      'name': name,
      'sales_notes': salesNotes,
      'lastModified': lastModified,
      'synced_date': syncedDate,
    };
  }
}
