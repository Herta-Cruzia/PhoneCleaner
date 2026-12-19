import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tidy_phone/core/models.dart';
import 'package:tidy_phone/ui/result_page.dart';

void main() {
  testWidgets('video rows get Watch and Compress, other files do not', (
    tester,
  ) async {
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
    expect(find.byTooltip('Watch'), findsOneWidget);
    expect(find.byTooltip('Compress instead of deleting'), findsOneWidget);
  });
}
