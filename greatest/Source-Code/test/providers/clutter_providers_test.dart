import 'package:clutterx/providers/clutter_providers.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('clears items and restores seed samples', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();

    final ProviderContainer container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);

    expect(container.read(clutterItemsProvider), hasLength(4));

    await container.read(clutterItemsProvider.notifier).clearAll();
    expect(container.read(clutterItemsProvider), isEmpty);

    await container.read(clutterItemsProvider.notifier).resetToSamples();
    expect(container.read(clutterItemsProvider), hasLength(4));
  });
}
