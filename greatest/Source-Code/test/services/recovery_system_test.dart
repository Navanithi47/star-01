import 'package:clutterx/models/processing_record.dart';
import 'package:clutterx/models/sqlite_models.dart';
import 'package:clutterx/providers/device_provider.dart';
import 'package:clutterx/providers/recovery_provider.dart';
import 'package:clutterx/services/clutter_database_service.dart';
import 'package:clutterx/services/device_platform_service.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeRecoveryPlatform extends DevicePlatformService {
  _FakeRecoveryPlatform(this.existingTargets);

  final Set<String> existingTargets;

  @override
  Future<bool> checkFileReferenceExists(String target) async {
    return existingTargets.contains(target);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test(
    'marks permanently erased files unavailable and keeps accessible originals recoverable',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      final ClutterDatabaseService db = await ClutterDatabaseService.open(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(db.close);

      final DateTime now = DateTime.utc(2026, 12, 31);

      await db.upsertMediaWithOriginalRef(
        media: MediaMetadata(
          id: 'm1',
          uri: 'content://media/1',
          displayName: 'alive.jpg',
          mediaType: 'image',
          sizeBytes: 3000000,
          capturedAt: now,
          updatedAt: now,
        ),
        originalRef: FileReference(
          id: 'orig1',
          mediaId: 'm1',
          role: 'original',
          filePath: 'content://media/1',
          fileSizeBytes: 3000000,
          createdAt: now,
        ),
      );
      await db.completeQueueJobAndRecordHistory(
        jobId: 'j1',
        optimizedRef: FileReference(
          id: 'opt1',
          mediaId: 'm1',
          role: 'optimized',
          filePath: '/data/opt1.jpg',
          fileSizeBytes: 1000000,
          createdAt: now,
        ),
        historyRecord: ProcessingRecord(
          id: 'h1',
          title: 'alive.jpg',
          operationType: 'compression',
          originalBytes: 3000000,
          processedBytes: 1000000,
          isRecoverable: true,
          createdAt: now,
        ),
      );

      await db.upsertMediaWithOriginalRef(
        media: MediaMetadata(
          id: 'm2',
          uri: 'content://media/2',
          displayName: 'erased.jpg',
          mediaType: 'image',
          sizeBytes: 2500000,
          capturedAt: now,
          updatedAt: now,
        ),
        originalRef: FileReference(
          id: 'orig2',
          mediaId: 'm2',
          role: 'original',
          filePath: 'content://media/2',
          fileSizeBytes: 2500000,
          createdAt: now,
        ),
      );
      await db.completeQueueJobAndRecordHistory(
        jobId: 'j2',
        optimizedRef: FileReference(
          id: 'opt2',
          mediaId: 'm2',
          role: 'optimized',
          filePath: '/data/opt2.jpg',
          fileSizeBytes: 900000,
          createdAt: now,
        ),
        historyRecord: ProcessingRecord(
          id: 'h2',
          title: 'erased.jpg',
          operationType: 'compression',
          originalBytes: 2500000,
          processedBytes: 900000,
          isRecoverable: true,
          createdAt: now,
        ),
      );

      final ProviderContainer container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          clutterDatabaseProvider.overrideWithValue(db),
          devicePlatformServiceProvider.overrideWithValue(
            _FakeRecoveryPlatform(<String>{'content://media/1'}),
          ),
        ],
      );
      addTearDown(container.dispose);

      final List<RecoveryEntry> entries = await container.read(
        managedRecoveryEntriesProvider.future,
      );
      expect(entries, hasLength(2));

      final RecoveryEntry alive = entries.firstWhere((e) => e.id == 'h1');
      final RecoveryEntry erased = entries.firstWhere((e) => e.id == 'h2');

      expect(alive.status, RecoveryStatus.available);
      expect(erased.status, RecoveryStatus.permanentlyErased);
    },
  );
}
