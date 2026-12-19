import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tidy_phone/main.dart';
import 'package:tidy_phone/services/settings.dart';

void main() {
  testWidgets('home screen shows the cleaning tiles', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    await tester.pumpWidget(TidyApp(settings: settings));
    await tester.pump();
    expect(find.text('Tidy Phone'), findsOneWidget);
    expect(find.text('Junk files'), findsOneWidget);
    expect(find.text('Large files'), findsOneWidget);
    expect(find.text('Duplicate photos'), findsOneWidget);
  });
}
