import 'dart:async';
import 'dart:io';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ApiService', () {
    test(
      'GET retries once on transient SocketException and succeeds',
      () async {
        int attempts = 0;
        final client = MockClient((request) async {
          attempts++;
          if (attempts == 1) {
            throw const SocketException('Temporary offline');
          }
          return http.Response('{"ok":true}', 200);
        });

        final api = ApiService(client: client);
        final response = await api.get('https://api.example.test/ping');
        expect(attempts, 2);
        expect(response.statusCode, 200);
        expect(ApiService.tryDecodeJsonMap(response.body)?['ok'], isTrue);
      },
    );

    test('POST never auto-retries non-idempotent requests', () async {
      int attempts = 0;
      final client = MockClient((request) async {
        attempts++;
        throw const SocketException('Network lost');
      });

      final api = ApiService(client: client);
      await expectLater(
        () => api.post('https://api.example.test/submit', {'a': 1}),
        throwsA(isA<Exception>()),
      );
      expect(attempts, 1);
    });

    test(
      'DELETE omits body when data is null and encodes JSON when present',
      () async {
        final bodies = <String>[];
        final client = MockClient((request) async {
          bodies.add(request.body);
          return http.Response('{"deleted":true}', 200);
        });

        final api = ApiService(client: client);
        await api.delete('https://api.example.test/item/1', null);
        await api.delete('https://api.example.test/item/2', {'role': 'admin'});

        expect(bodies[0], isEmpty);
        expect(bodies[1], '{"role":"admin"}');
      },
    );

    test(
      'extractErrorMessage maps HTTP status codes and JSON error payloads',
      () {
        expect(
          ApiService.extractErrorMessage(
            http.Response('{"message":"Invalid OTP"}', 400),
          ),
          'Invalid OTP',
        );
        expect(
          ApiService.extractErrorMessage(
            http.Response('<html>502</html>', 502),
          ),
          contains('temporarily unavailable'),
        );
        expect(
          ApiService.extractErrorMessage(http.Response('', 401)),
          contains('session has expired'),
        );
        expect(
          ApiService.extractErrorMessage(http.Response('', 403)),
          contains('permission'),
        );
        expect(
          ApiService.extractErrorMessage(http.Response('', 404)),
          contains('not found'),
        );
        expect(
          ApiService.extractErrorMessage(http.Response('', 409)),
          contains('already exists'),
        );
        expect(
          ApiService.extractErrorMessage(http.Response('', 422)),
          contains('verify'),
        );
        expect(
          ApiService.extractErrorMessage(http.Response('', 429)),
          contains('Too many requests'),
        );
      },
    );

    test(
      'friendlyError never exposes raw URLs and classifies common exceptions',
      () {
        expect(
          ApiService.friendlyError(const SocketException('lookup failed')),
          contains('No internet connection'),
        );
        expect(
          ApiService.friendlyError(TimeoutException('timeout')),
          contains('timed out'),
        );
        expect(
          ApiService.friendlyError(
            Exception('ClientException: https://secret.internal/api?token=abc'),
            fallback: 'Safe fallback',
          ),
          'Safe fallback',
        );
      },
    );

    test('rejects invalid URLs before invoking HTTP client', () async {
      final client = MockClient((_) async => http.Response('', 200));
      final api = ApiService(client: client);
      await expectLater(
        () => api.post('/relative-without-host', {}),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('Endpoints', () {
    test('trims trailing slash and safely URI-encodes path & query params', () {
      dotenv.loadFromString(
        envString: 'API_BASE_URL=https://api.example.test/api/',
      );

      expect(Endpoints.baseUrl, 'https://api.example.test/api');
      expect(Endpoints.login, 'https://api.example.test/api/login');
      expect(
        Endpoints.addAnswer('id with/slash'),
        'https://api.example.test/api/question/add/id%20with%2Fslash/answer',
      );
      expect(
        Endpoints.getLeadByPhone(null),
        'https://api.example.test/api/leads/',
      );
      expect(
        Endpoints.clientRemarks('+91 9876543210'),
        'https://api.example.test/api/clients/remarks?phone=%2B91+9876543210',
      );
      expect(
        Endpoints.fetchAmaLeads('Adv. A & B', 20, null, search: 'loan 100%'),
        contains('search=loan+100%25'),
      );
    });
  });
}
