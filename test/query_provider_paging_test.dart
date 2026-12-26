import 'dart:convert';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Like the server, sends a cursor with every page that has queries.
class _PagedApi extends ApiService {
  _PagedApi(this.total);

  final int total;

  @override
  Future<http.Response> get(
    String url, {
    int maxRetries = 1,
    Map<String, String>? headers,
  }) async {
    final params = Uri.parse(url).queryParameters;
    final before = int.parse(params['lastSubmittedAt'] ?? '${total + 1}');
    final page = [
      for (var at = before - 1; at > 0 && at >= before - 10; at--)
        {
          'id': 'q$at',
          'query': 'Q$at',
          'status': 'pending',
          'submitted_at': at,
        },
    ];
    return http.Response(
      jsonEncode({
        'success': true,
        'queries': page,
        'nextPageCursor': page.isEmpty ? null : page.last['submitted_at'],
      }),
      200,
    );
  }
}

void main() {
  testWidgets('a page that is not full is the last one', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final provider = QueryProvider(apiService: _PagedApi(12));
    addTearDown(provider.dispose);

    Future<void> fetch({String? cursor}) => provider.fetchQueries(
      context: context,
      role: 'client',
      phone: '9999999999',
      lastDocId: cursor,
      append: cursor != null,
    );

    await fetch();
    expect(provider.pendingQueries, hasLength(10));
    expect(provider.nextCursorFor('pending'), '3');

    await fetch(cursor: provider.nextCursorFor('pending'));
    expect(provider.pendingQueries, hasLength(12));
    expect(provider.nextCursorFor('pending'), isNull);
    expect(provider.nextPageCursor, isNull);
  });
}
