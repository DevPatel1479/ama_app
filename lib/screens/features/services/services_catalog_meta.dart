import 'dart:convert';

import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:flutter/material.dart';

/// Client-side visual & guided-intake metadata for live Firestore services.
/// Keeps Firestore schemas completely untouched while providing icons,
/// response SLAs, and quick sub-issue chips for each practice area.
class ServiceCatalogMeta {
  final IconData icon;
  final String responseSla;
  final List<String> subIssues;

  const ServiceCatalogMeta({
    required this.icon,
    required this.responseSla,
    required this.subIssues,
  });

  static const ServiceCatalogMeta fallback = ServiceCatalogMeta(
    icon: Icons.balance_rounded,
    responseSla: '~20 min',
    subIssues: [
      'Free Consultation',
      'Legal Notice / Reply',
      'Case Evaluation',
      'Urgent Advice',
    ],
  );

  static ServiceCatalogMeta forTitle(String title) {
    final key = title.trim().toLowerCase();

    if (key.contains('loan') || key.contains('settlement')) {
      return const ServiceCatalogMeta(
        icon: Icons.currency_rupee_rounded,
        responseSla: '~15 min',
        subIssues: [
          'Credit Card Overdue',
          'Personal Loan Default',
          'Recovery Harassment',
          'Legal Notice Received',
        ],
      );
    }
    if (key.contains('bank') || key.contains('finance')) {
      return const ServiceCatalogMeta(
        icon: Icons.account_balance_rounded,
        responseSla: '~20 min',
        subIssues: [
          'Account Frozen',
          'Cheque Bounce (Sec 138)',
          'SARFAESI / DRT Notice',
          'NBFC / Bank Dispute',
        ],
      );
    }
    if (key.contains('real estate') || key.contains('property')) {
      return const ServiceCatalogMeta(
        icon: Icons.home_work_rounded,
        responseSla: '~30 min',
        subIssues: [
          'Builder Delay / RERA',
          'Property Dispute',
          'Title Verification',
          'Tenant / Landlord Issue',
        ],
      );
    }
    if (key.contains('cyber') || RegExp(r'\bit\b').hasMatch(key)) {
      return const ServiceCatalogMeta(
        icon: Icons.shield_outlined,
        responseSla: '~15 min',
        subIssues: [
          'Cyber Cell Bank Freeze',
          'Online Scam / Fraud',
          'Account Lien Removal',
          'Online Harassment',
        ],
      );
    }
    if (key.contains('corporate') || key.contains('startup')) {
      return const ServiceCatalogMeta(
        icon: Icons.business_center_rounded,
        responseSla: '~30 min',
        subIssues: [
          'Company / LLP Setup',
          'Contract Review',
          'B2B Payment Recovery',
          'MSME Compliance',
        ],
      );
    }
    if (key.contains('draft')) {
      return const ServiceCatalogMeta(
        icon: Icons.edit_document,
        responseSla: 'Same day',
        subIssues: [
          'Send Legal Notice',
          'Reply to Legal Notice',
          'NDA / Agreement',
          'Deed / Will Drafting',
        ],
      );
    }
    if (key.contains('criminal')) {
      return const ServiceCatalogMeta(
        icon: Icons.gavel_rounded,
        responseSla: '~15 min',
        subIssues: [
          'Bail / Anticipatory Bail',
          'FIR / Police Summons',
          'Financial Fraud Defense',
          'Trial Representation',
        ],
      );
    }
    if (key.contains('intellectual') ||
        key.contains('ipr') ||
        key.contains('trademark')) {
      return const ServiceCatalogMeta(
        icon: Icons.copyright_rounded,
        responseSla: '~30 min',
        subIssues: [
          'Trademark Filing',
          'Objection / Opposition',
          'Copyright Protection',
          'Brand Infringement',
        ],
      );
    }
    if (key.contains('arbitration')) {
      return const ServiceCatalogMeta(
        icon: Icons.handshake_outlined,
        responseSla: '~20 min',
        subIssues: [
          'Loan Arbitration Notice',
          'Commercial Arbitration',
          'Challenge Award (Sec 34)',
          'Arbitrator Appointment',
        ],
      );
    }
    if (key.contains('civil')) {
      return const ServiceCatalogMeta(
        icon: Icons.description_outlined,
        responseSla: '~30 min',
        subIssues: [
          'Money Recovery Suit',
          'Stay / Injunction',
          'Family Property Partition',
          'Contract Dispute',
        ],
      );
    }
    if (key.contains('litigation')) {
      return const ServiceCatalogMeta(
        icon: Icons.account_balance_outlined,
        responseSla: '~30 min',
        subIssues: [
          'Court Summons',
          'Appeal / Revision',
          'NCLT / DRT Matter',
          'Consumer Court',
        ],
      );
    }
    if (key.contains('entertainment') || key.contains('media')) {
      return const ServiceCatalogMeta(
        icon: Icons.movie_creation_outlined,
        responseSla: '~45 min',
        subIssues: [
          'Talent / Creator Contract',
          'Music & IP Licensing',
          'Royalty Dispute',
          'OTT Compliance',
        ],
      );
    }
    if (key.contains('other')) {
      return const ServiceCatalogMeta(
        icon: Icons.add_rounded,
        responseSla: '~20 min',
        subIssues: [
          'General Legal Advice',
          'Legal Notice / Reply',
          'Document / Case Review',
          'Other Legal Matter',
        ],
      );
    }
    return fallback;
  }

  /// Checks whether a Firestore service title corresponds to a client's
  /// active `service_type` returned by `GET /api/clients/check-service-type`.
  static bool matchesClientServiceType(
    String serviceTitle,
    String? clientServiceType,
  ) {
    final active = clientServiceType?.trim().toLowerCase() ?? '';
    if (active.isEmpty) return false;
    final title = serviceTitle.trim().toLowerCase();
    return title == active || title.contains(active) || active.contains(title);
  }
}

/// One-time local handoff so a Guest who enters Name / Phone / Legal Concern on
/// the Services screen sees those exact details pre-filled on Signup.
class PendingSignupPrefill {
  static const String _storageKey = 'pendingSignupPrefill';

  final String name;
  final String phone;
  final String query;

  const PendingSignupPrefill({
    required this.name,
    required this.phone,
    required this.query,
  });

  static Future<void> save({
    required String name,
    required String phone,
    required String query,
  }) async {
    final payload = jsonEncode({
      'name': name.trim(),
      'phone': phone.trim(),
      'query': query.trim(),
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    await LocalStorageHelper.saveString(_storageKey, payload);
  }

  static Future<PendingSignupPrefill?> consume({
    Duration maxAge = const Duration(minutes: 30),
  }) async {
    final raw = await LocalStorageHelper.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    await LocalStorageHelper.clear(_storageKey);
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final ts = map['ts'] as int?;
      if (ts != null) {
        final age = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(ts),
        );
        if (age > maxAge) return null;
      }
      return PendingSignupPrefill(
        name: (map['name'] ?? '').toString(),
        phone: (map['phone'] ?? '').toString(),
        query: (map['query'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }
}
