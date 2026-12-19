import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tidy_phone/core/models.dart';
import 'package:tidy_phone/services/skip_list.dart';
import 'package:tidy_phone/ui/result_page.dart';

void main() {
  testWidgets('skipped items are hidden and Skip button keeps selection', (
    tester,
  ) async {
    SkipList.instance = SkipList.memory();
    final a = CleanItem(
      id: 'a',
      title: 'a.zip',
      subtitle: '',
      size: 100,
      path: '/a.zip',
    );
    final b = CleanItem(
      id: 'b',
      title: 'b.zip',
      subtitle: '',
      size: 200,
      path: '/b.zip',
    );
    await SkipList.instance.add([a]);
    await tester.pumpWidget(
      MaterialApp(
        home: ResultPage(title: 'T', items: [a, b], emptyText: 'none'),
      ),
    );
    expect(find.text('a.zip'), findsNothing);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.text('b.zip'), findsNothing);
    expect(SkipList.instance.count, 2);
    expect(SkipList.instance.bytes, 300);
  });
}
