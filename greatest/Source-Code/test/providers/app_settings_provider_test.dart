import 'package:clutterx/models/app_settings.dart';
import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/providers/app_settings_provider.dart';
import 'package:clutterx/services/auto_photo_detector.dart';
import 'package:clutterx/services/clutter_database_service.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('persists AppSettings in SQLite and applies folder exclusions', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final ClutterDatabaseService db = await ClutterDatabaseService.open(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);

    final ProviderContainer container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        clutterDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(appSettingsProvider.notifier);
    await notifier.updateSettings(
      (AppSettings s) => s.copyWith(
        protectOriginals: true,
        wifiOnly: true,
        chargingOnly: true,
        compressionQuality: 75,
      ),
    );
    await notifier.addExcludedFolder('WhatsApp Images');

    final AppSettings saved = container.read(appSettingsProvider);
    expect(saved.protectOriginals, isTrue);
    expect(saved.wifiOnly, isTrue);
    expect(saved.chargingOnly, isTrue);
    expect(saved.compressionQuality, 75);
    expect(saved.excludedFolders, contains('WhatsApp Images'));

    // Verify SQLite actually persisted the JSON payload.
    final String? dbRaw = await db.getPreference('clutterx.app_settings.v1');
    expect(dbRaw, isNotNull);
    expect(AppSettings.decode(dbRaw!).compressionQuality, 75);

    // Verify AutoPhotoDetector excludes items in excluded folders.
    final GalleryMediaItem excludedPhoto = GalleryMediaItem(
      mediaId: 9,
      uri: 'content://media/9',
      displayName: 'IMG_WA.jpg',
      mediaType: 'image',
      sizeBytes: 2000000,
      bucketName: 'WhatsApp Images',
      relativePath: 'Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/',
      capturedAt: DateTime.utc(2026, 12, 31),
    );

    expect(
      AutoPhotoDetector.isEligibleForAutoQueue(
        item: excludedPhoto,
        seenOrOptimizedUris: const <String>{},
        settings: saved,
      ),
      isFalse,
    );
  });
}
