import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tidy_phone/core/models.dart';
import 'package:tidy_phone/services/skip_list.dart';
import 'package:tidy_phone/ui/result_page.dart';
import 'package:tidy_phone/ui/review_page.dart';

CleanItem item(String id, int size) => CleanItem(
  id: id,
  title: '$id.zip',
  subtitle: '',
  size: size,
  path: '/$id.zip',
  assetId: null,
);

void main() {
  test(
    'marks: essential and safe hidden, selected stays, unreviewed excludes all',
    () async {
      final l = SkipList.instance = SkipList.memory();
      final a = item('a', 1),
          b = item('b', 2),
          c = item('c', 4),
          d = item('d', 8);
      await l.set([a], Mark.essential);
      await l.set([b], Mark.safe);
      await l.set([c], Mark.selected);
      final all = [a, b, c, d];
      expect(l.hide(all).map((e) => e.id), ['c', 'd']);
      expect(l.unreviewed(all).map((e) => e.id), ['d']);
      expect(l.selectedOf(all).map((e) => e.id), ['c']);
      expect(l.bytesOf(Mark.safe), 2);
      await l.clearMark(Mark.safe);
      expect(l.hide(all).length, 3);
    },
  );

  testWidgets(
    'result page: hides decided items, restores saved selection, marks selected as essential',
    (tester) async {
      final l = SkipList.instance = SkipList.memory();
      final a = item('a', 100), b = item('b', 200), c = item('c', 300);
      await l.set([a], Mark.essential);
      await l.set([c], Mark.selected);
      await tester.pumpWidget(
        MaterialApp(
          home: ResultPage(title: 'T', items: [a, b, c], emptyText: 'none'),
        ),
      );
      expect(find.text('a.zip'), findsNothing);
      expect(
        find.text('Delete 1 · 300 B'),
        findsOneWidget,
      ); // c restored as selected
      await tester.tap(find.byTooltip('Mark selected as'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Essential, never touch'));
      await tester.pumpAndSettle();
      expect(find.text('c.zip'), findsNothing);
      expect(l.statusOf('c'), Mark.essential);
      expect(find.text('b.zip'), findsOneWidget);
    },
  );

  testWidgets(
    'review page saves decisions as you go and carries earlier picks',
    (tester) async {
      final l = SkipList.instance = SkipList.memory();
      CleanItem photo(String id, int size) =>
        CleanItem(id: id, title: id, subtitle: 'x', size: size, assetId: id);
    final a = photo('a', 10), b = photo('b', 20), old = photo('old', 40);
      await tester.pumpWidget(
        MaterialApp(
          home: ReviewPage(
            title: 'Shots',
            items: [a, b],
            carried: [old],
            persist: true,
          ),
        ),
      );
      // The photo card needs a real asset, so drive the buttons by tooltip/label only.
      await tester.tap(find.text('Safe'));
      await tester.pump();
      expect(l.statusOf('a'), Mark.safe);
      await tester.tap(find.byTooltip('Essential: never show again'));
      await tester.pump();
      expect(l.statusOf('b'), Mark.essential);
      // Done screen counts the carried pick.
      expect(find.text('1 marked for deletion'), findsOneWidget);
    },
  );
}
