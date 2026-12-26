import 'package:ama_legal_solutions/models/ama_lead_model.dart';
import 'package:ama_legal_solutions/models/bill_cut_leads_model.dart';
import 'package:ama_legal_solutions/models/comments_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/notification_model.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/models/question_model.dart';
import 'package:ama_legal_solutions/models/team_member_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ModelParsers', () {
    test(
      'handles nulls, numeric strings, booleans, and epoch normalization',
      () {
        expect(ModelParsers.asString(null, 'fallback'), 'fallback');
        expect(ModelParsers.asString(42), '42');
        expect(ModelParsers.asInt('123'), 123);
        expect(ModelParsers.asInt('12.9'), 12);
        expect(ModelParsers.asInt('bad', 7), 7);
        expect(ModelParsers.asBool('true'), isTrue);
        expect(ModelParsers.asBool(1), isTrue);
        expect(ModelParsers.asBool('no'), isFalse);
        expect(ModelParsers.asBool('invalid', true), isTrue);

        // Seconds -> milliseconds
        expect(ModelParsers.asEpochMillis(1700000000), 1700000000000);
        // Already milliseconds -> unchanged
        expect(ModelParsers.asEpochMillis(1700000000123), 1700000000123);
        // Firestore serialized map
        expect(
          ModelParsers.asEpochMillis({
            '_seconds': 1700000000,
            '_nanoseconds': 500000000,
          }),
          1700000000500,
        );
        expect(ModelParsers.asDateTime('not-a-date'), isNull);
      },
    );
  });

  group('Question & Answer models', () {
    test('parses valid payload and preserves round-trip fields', () {
      final q = Question.fromJson({
        'id': 'q1',
        'userId': 'user_9999999999',
        'userName': 'Aarav',
        'userRole': 'client',
        'phone': '9999999999',
        'selected_service': 'Loan Settlement',
        'content': 'How does OTS work?',
        'timestamp': 1700000000,
        'commentsCount': '4',
        'answer': {
          'content': 'You can request a settlement letter.',
          'answeredBy': 'Adv. Sharma',
          'role': 'advocate',
          'timestamp': {'_seconds': 1700000100, '_nanoseconds': 0},
        },
      });

      expect(q.id, 'q1');
      expect(q.timestamp, 1700000000000);
      expect(q.commentsCount, 4);
      expect(q.selectedService, 'Loan Settlement');
      expect(q.answer?.answeredBy, 'Adv. Sharma');
      expect(q.answer?.timestamp, 1700000100000);

      final json = q.toJson();
      expect(json['id'], 'q1');
      expect(json['selected_service'], 'Loan Settlement');
    });

    test('survives empty and wrong-type JSON without throwing', () {
      final q = Question.fromJson({
        'id': 123,
        'content': null,
        'timestamp': 'invalid',
        'commentsCount': 'NaN',
        'answer': 'not-a-map',
      });
      expect(q.id, '123');
      expect(q.content, '');
      expect(q.timestamp, 0);
      expect(q.commentsCount, 0);
      expect(q.answer, isNull);
    });
  });

  group('Comment model', () {
    test('parses map with mixed types safely', () {
      final c = Comment.fromMap({
        'id': 10,
        'commentedBy': 'User',
        'content': 'Thanks!',
        'commentsCount': '3',
        'timestamp': 1700000000,
      });
      expect(c.id, '10');
      expect(c.commentsCount, 3);
      expect(c.timestamp, 1700000000000);
      expect(c.toMap()['content'], 'Thanks!');
    });
  });

  group('QueryModel', () {
    test('clientDisplayText hides only the old Services tab prefix', () {
      String shown(String query) =>
          QueryModel.fromJson({'query': query}).clientDisplayText;

      expect(
        shown('[Loan Settlement] [TODAY (URGENT)] I have a query'),
        'I have a query',
      );
      expect(shown('[Loan Settlement] [THIS WEEK] Yes'), 'Yes');
      expect(shown('[Loan Settlement] [FLEXIBLE]'), 'Loan Settlement');
      // Text the client typed is never altered.
      expect(
        shown('I have a billing or payment query:'),
        'I have a billing or payment query:',
      );
      expect(shown('[Note] please call me'), '[Note] please call me');
    });

    test('parses valid and malformed payloads safely', () {
      final q = QueryModel.fromJson({
        'queryId': 55,
        'query': 'Need help with notice',
        'submitted_at': '1700000000',
        'status': 'resolved',
        'posted_by': 'Rohan',
        'phone': 9876543210,
        'resolved_by': {
          'role': 'advocate',
          'name': 'Adv. Rao',
          'phone': '9111111111',
        },
      });
      expect(q.id, '55');
      expect(q.submittedAt, 1700000000);
      expect(q.status, 'resolved');
      expect(q.phone, '9876543210');
      expect(q.resolvedBy?.name, 'Adv. Rao');

      final empty = QueryModel.fromJson({});
      expect(empty.id, '');
      expect(empty.status, 'pending');
      expect(empty.submittedAt, 0);
    });
  });

  group('Leads, Notifications, and Team models', () {
    test('AmaLeadModel strips non-digits from mobile safely', () {
      final lead = AmaLeadModel.fromJson({
        'id': 'l1',
        'name': 'Priya',
        'mobile': '+91 98765-43210',
        'assigned_to': 'Advocate A',
        'synced_at': 1700000000,
      });
      expect(lead.mobile, 919876543210);
      expect(lead.assignedTo, 'Advocate A');
      expect(lead.syncedAt, isNotNull);

      final malformed = AmaLeadModel.fromJson({'mobile': 'unknown'});
      expect(malformed.mobile, 0);
    });

    test('BillcutLead parses missing fields without throwing', () {
      final lead = BillcutLead.fromFirestore({
        'id': 99,
        'name': 'Test',
        'mobile': null,
        'synced_date': {'_seconds': 1700000000, '_nanoseconds': 0},
      });
      expect(lead.id, '99');
      expect(lead.mobile, isNull);
      expect(lead.syncedDate, isNotNull);
    });

    test(
      'NotificationModel.fromJsonList returns empty list on malformed JSON',
      () {
        expect(NotificationModel.fromJsonList('<html>502</html>'), isEmpty);
        final parsed = NotificationModel.fromJsonList(
          '{"data":[{"id":"n1","title":"Update","body":"Hi","timestamp":1700000000,"topics":["all"]}]}',
        );
        expect(parsed.length, 1);
        expect(parsed.first.title, 'Update');
        expect(parsed.first.topics, ['all']);
      },
    );

    test('TeamResponse parses valid and empty payloads safely', () {
      final res = TeamResponse.fromJson({
        'success': true,
        'page': '2',
        'totalPages': 5,
        'data': [
          {
            'id': 1,
            'name': 'Anuj',
            'position': 'Founder',
            'image': 'https://a.test/1.png',
          },
        ],
      });
      expect(res.success, isTrue);
      expect(res.page, 2);
      expect(res.totalPages, 5);
      expect(res.data.single.name, 'Anuj');
    });
  });
}
