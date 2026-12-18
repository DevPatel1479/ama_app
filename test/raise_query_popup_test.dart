import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/raise_query_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingQueryProvider extends QueryProvider {
  String? lastSubmittedQuery;
  bool? lastFileDispute;

  @override
  Future<bool> raiseQuery({
    required BuildContext context,
    required String role,
    required String phone,
    required String name,
    required String queryText,
    bool? fileDispute,
    String? selectedService,
    String? customSuccessMessage,
    bool showSuccessToast = true,
  }) async {
    lastSubmittedQuery = queryText;
    lastFileDispute = fileDispute;
    return true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'userRole': 'client',
      'userPhone': '9999999999',
      'userName': 'Aarav Sharma',
    });
  });

  testWidgets(
    'showRaiseQueryPopup closes via cross icon and submits query cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final provider = _RecordingQueryProvider();
      addTearDown(provider.dispose);

      bool? lastPopupResult;

      await tester.pumpWidget(
        ChangeNotifierProvider<QueryProvider>.value(
          value: provider,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Ask your Lawyer Underlying Screen'),
                      ElevatedButton(
                        onPressed: () async {
                          lastPopupResult = await showRaiseQueryPopup(
                            context,
                            isDark: false,
                          );
                        },
                        child: const Text('Ask Query'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // 1. Open popup and verify UI + close via small cross icon
      await tester.tap(find.text('Ask Query'));
      await tester.pumpAndSettle();

      expect(find.text('Talk to a Lawyer'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.text('Submit Query'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(lastPopupResult, isFalse);
      expect(find.text('Talk to a Lawyer'), findsNothing);
      expect(find.text('Ask your Lawyer Underlying Screen'), findsOneWidget);

      // 2. Re-open popup, validate empty submit, then submit a real query
      await tester.tap(find.text('Ask Query'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Submit Query'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please enter your query before submitting.'),
        findsOneWidget,
      );
      expect(provider.lastSubmittedQuery, isNull);

      await tester.enterText(
        find.byType(TextField),
        'Please share the latest HDFC offer status.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Submit Query'));
      await tester.pumpAndSettle();

      expect(lastPopupResult, isTrue);
      expect(
        provider.lastSubmittedQuery,
        'Please share the latest HDFC offer status.',
      );
      expect(provider.lastFileDispute, isFalse);
      expect(find.text('Talk to a Lawyer'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
