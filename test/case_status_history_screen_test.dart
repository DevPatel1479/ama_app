import 'package:ama_legal_solutions/models/remark_response_model.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/case_status_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _TestRemarksProvider extends RemarksProvider {
  final List<RemarkItem> _items;

  _TestRemarksProvider(this._items);

  @override
  bool get loading => false;

  @override
  String? get errorMessage => null;

  @override
  List<RemarkItem> get remarks => _items;

  @override
  Future<void> fetchRemarks(String baseUrl, String phone) async {}
}

List<RemarkItem> _sampleRemarks() {
  final base = DateTime(2026, 11, 30, 14, 40);
  return [
    RemarkItem(
      index: 6,
      remarks: 'Follow-Up Continuing',
      createdAt: base.millisecondsSinceEpoch,
    ),
    RemarkItem(
      index: 5,
      remarks: 'Progress Ongoing',
      createdAt: base.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
    ),
    RemarkItem(
      index: 4,
      remarks: 'Team Assessing',
      createdAt: base.subtract(const Duration(days: 14)).millisecondsSinceEpoch,
    ),
    RemarkItem(
      index: 3,
      remarks: 'Revised Proposal',
      createdAt: base.subtract(const Duration(days: 21)).millisecondsSinceEpoch,
    ),
  ];
}

void main() {
  testWidgets(
    'CaseStatusHistoryScreen expands and collapses cards without RenderFlex overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final provider = _TestRemarksProvider(_sampleRemarks());
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<RemarksProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: CaseStatusHistoryScreen(isDark: false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // Verify timeline-only UI (no Ask Lawyer actions).
      expect(find.textContaining('Ask Lawyer'), findsNothing);
      expect(find.textContaining('Have a question'), findsNothing);

      // Rapidly switch expanded cards and step every 16ms across animation
      // frames to ensure zero RenderFlex overflow errors occur mid-transition.
      Future<void> tapAndStepFrames(String title) async {
        final finder = find.text(title);
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(finder, 120);
        }
        await tester.ensureVisible(finder);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(finder);
        for (var i = 0; i < 16; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
      }

      await tapAndStepFrames('Progress Ongoing');
      expect(find.textContaining('Recorded '), findsOneWidget);
      expect(find.text('Copy'), findsNothing);
      await tapAndStepFrames('Team Assessing');
      await tapAndStepFrames('Revised Proposal');
      await tapAndStepFrames('Revised Proposal'); // collapse back
      await tapAndStepFrames('Team Assessing');
      await tapAndStepFrames('Team Assessing'); // collapse back

      // Verify sort button toggles cleanly without exceptions.
      await tester.tap(find.text('Newest'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Oldest'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
