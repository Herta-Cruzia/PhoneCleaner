import 'package:flutter_test/flutter_test.dart';
import 'package:tidy_phone/core/models.dart';
import 'package:tidy_phone/ui/review_page.dart';
import 'package:material_ui/material_ui.dart';

CleanItem item(String id, int size) =>
    CleanItem(id: id, title: id, subtitle: 'x', size: size, assetId: id);

void main() {
  testWidgets('delete every version marks the whole group, keeper included', (
    tester,
  ) async {
    final items = [
      item('a1', 100),
      item('a2', 100),
      item('a3', 100),
      item('b1', 50),
      item('b2', 50),
    ];
    final groupOf = {'a1': 0, 'a2': 0, 'a3': 0, 'b1': 1, 'b2': 1};
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(title: 'Review', items: items, groupOf: groupOf),
      ),
    );
    await tester.pump();

    // Keep the first photo of group A, then change mind and delete every version.
    await tester.tap(find.text('Keep'));
    await tester.pump();
    await tester.tap(find.text('Delete every version of this photo'));
    await tester.pump();

    // Now on group B. Keep both.
    await tester.tap(find.text('Keep'));
    await tester.pump();
    await tester.tap(find.text('Keep'));
    await tester.pump();

    expect(find.text('3 marked for deletion'), findsOneWidget);
  });

  testWidgets('no delete-all button when items have no group', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(title: 'Review', items: [item('a', 1), item('b', 1)]),
      ),
    );
    await tester.pump();
    expect(find.text('Delete every version of this photo'), findsNothing);
  });
}
