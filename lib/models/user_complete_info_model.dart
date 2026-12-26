import 'package:ama_legal_solutions/models/model_parsers.dart';

class UserCompleteInfoModel {
  final String email;
  final List<DocumentModel> documents;
  final String monthlyFees;
  final String leadId;
  final List<BankModel> banks;
  final String tenure;
  final String dob;
  final String phone;
  final String name;
  final String city;
  final String panNumber;
  final String aadharNumber;
  final String occupation;
  final String status;

  // Extra fields from API
  final String? allocAdv;
  final Map<String, dynamic>? allocAdvAt;
  final String? allocAdvSecondary;
  final Map<String, dynamic>? allocAdvSecondaryAt;
  final String? monthlyIncome;
  final String? advocatePhoneNumber;
  final String? personalLoanDues;
  final String? assignedTo;
  final String? startDate;
  final String? advStatus;
  final String? creditCardDues;
  final String? sourceDatabase;
  final bool? requestLetter;
  final bool? convertedFromLead;
  final bool? sentAgreement;
  final Map<String, dynamic>? lastUpdated;
  final Map<String, dynamic>? convertedAt;
  final Map<String, dynamic>? lastModified;
  final String? remarks;

  UserCompleteInfoModel({
    required this.email,
    required this.documents,
    required this.monthlyFees,
    required this.leadId,
    required this.banks,
    required this.tenure,
    required this.dob,
    required this.phone,
    required this.name,
    required this.city,
    required this.panNumber,
    required this.aadharNumber,
    required this.occupation,
    required this.status,
    this.allocAdv,
    this.allocAdvAt,
    this.allocAdvSecondary,
    this.allocAdvSecondaryAt,
    this.monthlyIncome,
    this.advocatePhoneNumber,
    this.personalLoanDues,
    this.assignedTo,
    this.startDate,
    this.advStatus,
    this.creditCardDues,
    this.sourceDatabase,
    this.requestLetter,
    this.convertedFromLead,
    this.sentAgreement,
    this.lastUpdated,
    this.convertedAt,
    this.lastModified,
    this.remarks,
  });

  /// The primary advocate's name, or null when the CRM has none (it also stores
  /// placeholders such as "N/A").
  String? get assignedAdvocateName {
    final name = (allocAdv ?? '').trim();
    const placeholders = {'', '-', 'n/a', 'none', 'null'};
    return placeholders.contains(name.toLowerCase()) ? null : name;
  }

  factory UserCompleteInfoModel.fromJson(Map<String, dynamic> json) {
    return UserCompleteInfoModel(
      email: ModelParsers.asString(json['email']),
      documents: ModelParsers.asMapList(
        json['documents'],
      ).map(DocumentModel.fromJson).toList(),
      monthlyFees: ModelParsers.asString(json['monthlyFees']),
      leadId: ModelParsers.asString(json['leadId']),
      banks: ModelParsers.asMapList(
        json['banks'],
      ).map(BankModel.fromJson).toList(),
      tenure: ModelParsers.asString(json['tenure']),
      dob: ModelParsers.asString(json['dob']),
      phone: ModelParsers.asString(json['phone']),
      name: ModelParsers.asString(json['name']),
      city: ModelParsers.asString(json['city']),
      panNumber: ModelParsers.asString(json['panNumber']),
      aadharNumber: ModelParsers.asString(json['aadharNumber']),
      occupation: ModelParsers.asString(json['occupation']),
      status: ModelParsers.asString(json['status']),

      // Extra fields
      allocAdv: ModelParsers.asNullableString(json['alloc_adv']),
      allocAdvAt: ModelParsers.asMap(json['alloc_adv_at']),
      allocAdvSecondary: ModelParsers.asNullableString(
        json['alloc_adv_secondary'],
      ),
      allocAdvSecondaryAt: ModelParsers.asMap(json['alloc_adv_secondary_at']),
      monthlyIncome: ModelParsers.asNullableString(json['monthlyIncome']),
      advocatePhoneNumber: ModelParsers.asNullableString(
        json['advocate_phonenumber'],
      ),
      personalLoanDues: ModelParsers.asNullableString(json['personalLoanDues']),
      assignedTo: ModelParsers.asNullableString(json['assignedTo']),
      startDate: ModelParsers.asNullableString(json['startDate']),
      advStatus: ModelParsers.asNullableString(json['adv_status']),
      creditCardDues: ModelParsers.asNullableString(json['creditCardDues']),
      sourceDatabase: ModelParsers.asNullableString(json['source_database']),
      requestLetter: ModelParsers.asNullableBool(json['request_letter']),
      convertedFromLead: ModelParsers.asNullableBool(json['convertedFromLead']),
      sentAgreement: ModelParsers.asNullableBool(json['sentAgreement']),
      lastUpdated: ModelParsers.asMap(json['lastUpdated']),
      convertedAt: ModelParsers.asMap(json['convertedAt']),
      lastModified: ModelParsers.asMap(json['lastModified']),
      remarks: ModelParsers.asNullableString(json['remarks']),
    );
  }
}

/// Bank Model
class BankModel {
  final String bankName;
  final String loanAmount;
  final String id;
  final String accountNumber;
  final String loanType;
  final bool settled;
  BankModel({
    required this.bankName,
    required this.loanAmount,
    required this.id,
    required this.accountNumber,
    required this.loanType,
    required this.settled,
  });

  factory BankModel.fromJson(Map<String, dynamic> json) {
    return BankModel(
      bankName: ModelParsers.asString(json['bankName']),
      loanAmount: ModelParsers.asString(json['loanAmount']),
      id: ModelParsers.asString(json['id']),
      accountNumber: ModelParsers.asString(json['accountNumber']),
      loanType: ModelParsers.asString(json['loanType']),
      settled: ModelParsers.asBool(json['settled']),
    );
  }
}

/// Document Model
class DocumentModel {
  final String name;
  final String htmlUrl;
  final String accountType;
  final String bankName;
  final String createdAt;
  final String url;
  final String type;

  DocumentModel({
    required this.name,
    required this.htmlUrl,
    required this.accountType,
    required this.bankName,
    required this.createdAt,
    required this.url,
    required this.type,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    return DocumentModel(
      name: ModelParsers.asString(json['name']),
      htmlUrl: ModelParsers.asString(json['htmlUrl']),
      accountType: ModelParsers.asString(json['accountType']),
      bankName: ModelParsers.asString(json['bankName']),
      createdAt: ModelParsers.asString(json['createdAt']),
      url: ModelParsers.asString(json['url']),
      type: ModelParsers.asString(json['type']),
    );
  }
}
