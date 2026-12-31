import 'package:clutterx/app.dart';
import 'package:clutterx/core/constants/app_constants.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ClutterX shows splash and onboarding on first launch', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();

    Widget buildApp() {
      return ProviderScope(
        key: UniqueKey(),
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
        child: const ClutterXApp(),
      );
    }

    await tester.pumpWidget(buildApp());
    expect(find.text('Less Clutter. More Space.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    expect(find.text('Less Clutter. More Space.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('onboarding_next_button')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('onboarding_next_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Find & update items fast'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('onboarding_next_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Private by design'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('onboarding_next_button')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(preferences.getBool(AppConstants.onboardingStorageKey), isTrue);

    // Rebuild the app and verify splash skips onboarding now that it is saved.
    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('ClutterX navigates, adds an item, and persists it', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.onboardingStorageKey: true,
    });
    final SharedPreferences preferences = await SharedPreferences.getInstance();

    Widget buildApp() {
      return ProviderScope(
        key: UniqueKey(),
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
        child: const ClutterXApp(),
      );
    }

    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    expect(find.text('ClutterX'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Smart Compression'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Smart Compression'));
    await tester.pumpAndSettle();
    expect(find.text('Smart Compression'), findsWidgets);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Clutter Items'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clutter Items'));
    await tester.pumpAndSettle();

    expect(find.text('Clutter items'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('items_add_fab')));
    await tester.pumpAndSettle();

    expect(find.text('Add clutter'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('add_item_title_field')),
      'Test clutter item',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('add_item_location_field')),
      'Test shelf',
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('add_item_save_button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add clutter'), findsNothing);
    expect(find.text('Test clutter item'), findsOneWidget);

    // Rebuild the app with the same preferences to verify local persistence.
    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Clutter Items'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clutter Items'));
    await tester.pumpAndSettle();

    expect(find.text('Test clutter item'), findsOneWidget);
  });
}
