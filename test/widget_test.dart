import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/app.dart';
import 'package:wow_clone/state/providers.dart';

void main() {
  testWidgets('First launch shows onboarding explaining semantic clues',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const WonderWordsApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Swipe to Form Words'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Clues, Not Spoilers'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Daily Puzzles & Bonus Jar'), findsOneWidget);
  });
}
