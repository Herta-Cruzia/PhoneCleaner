import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tidy_phone/core/models.dart';
import 'package:tidy_phone/ui/result_page.dart';

void main() {
  testWidgets('only video rows offer Compress', (tester) async {
    final items = [
      CleanItem(
        id: '/a/movie.mp4',
        title: 'movie.mp4',
        subtitle: '/a',
        size: 200 << 20,
        path: '/a/movie.mp4',
      ),
      CleanItem(
        id: '/a/backup.zip',
        title: 'backup.zip',
        subtitle: '/a',
        size: 300 << 20,
        path: '/a/backup.zip',
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: ResultPage(
          title: 'Large files',
          items: items,
          emptyText: 'none',
          offerCompress: true,
        ),
      ),
    );
    // Each row has a More menu. Only the video row offers Compress.
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    expect(find.text('Compress instead of deleting'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More').last);
    await tester.pumpAndSettle();
    expect(find.text('Compress instead of deleting'), findsNothing);
  });
}
