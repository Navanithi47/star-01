import 'package:clutterx/models/app_settings.dart';
import 'package:clutterx/models/device_status.dart';
import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/models/processing_record.dart';
import 'package:clutterx/models/sqlite_models.dart';
import 'package:clutterx/providers/app_settings_provider.dart';
import 'package:clutterx/providers/auto_photo_provider.dart';
import 'package:clutterx/providers/batch_optimization_provider.dart';
import 'package:clutterx/providers/device_provider.dart';
import 'package:clutterx/providers/gallery_scanner_provider.dart';
import 'package:clutterx/providers/processing_provider.dart';
import 'package:clutterx/providers/recovery_provider.dart';
import 'package:clutterx/services/adaptive_compression_engine.dart';
import 'package:clutterx/services/clutter_database_service.dart';
import 'package:clutterx/services/device_platform_service.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:clutterx/services/safe_replacement_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _EndToEndPlatformService extends DevicePlatformService {
  _EndToEndPlatformService({
    required this.permissions,
    required this.conditions,
  });

  DevicePermissionsStatus permissions;
  DeviceConditions conditions;
  final List<Map<String, Object?>> enqueuedWork = <Map<String, Object?>>[];
  final List<String> deletedUris = <String>[];
  int? lastScanLimit;

  @override
  Future<DevicePermissionsStatus> getPermissionsStatus() async => permissions;

  @override
  Future<DeviceConditions> getDeviceConditions() async => conditions;

  @override
  Future<GalleryScanPage> scanGalleryMedia({
    int limit = 30,
    int offset = 0,
  }) async {
    lastScanLimit = limit;
    return GalleryScanPage(
      items: <GalleryMediaItem>[
        GalleryMediaItem(
          mediaId: 501,
          uri: 'content://media/external/images/media/501',
          displayName: 'IMG_E2E.jpg',
          mediaType: 'image',
          mimeType: 'image/jpeg',
          sizeBytes: 4000000,
          width: 4000,
          height: 3000,
          capturedAt: DateTime.utc(2026, 12, 31),
        ),
      ],
      hasMore: false,
      nextOffset: 1,
    );
  }

  @override
  Future<AdaptiveCompressionResult> compressImageAdaptive({
    required GalleryMediaItem item,
    required CompressionPlan plan,
  }) async {
    return AdaptiveCompressionResult(
      originalBytes: item.sizeBytes,
      compressedBytes: 1200000,
      outputFormat: 'jpeg',
      width: item.width ?? 4000,
      height: item.height ?? 3000,
      preservedResolution: true,
      preservedTransparency: false,
      orientationPreserved: true,
      appliedQuality: plan.quality,
      verified: true,
      skipped: false,
      outputPath: '/data/user/0/com.clutterx.app/files/opt_${item.mediaId}.jpg',
    );
  }

  @override
  Future<bool> enqueueBackgroundCompression({
    required String jobId,
    required int mediaId,
    required String uri,
    required String title,
    int quality = 88,
    int? maxDimension,
    required int originalBytes,
    bool requiresCharging = false,
    bool requiresWifi = false,
  }) async {
    enqueuedWork.add(<String, Object?>{
      'jobId': jobId,
      'mediaId': mediaId,
      'requiresCharging': requiresCharging,
      'requiresWifi': requiresWifi,
      'quality': quality,
    });
    return true;
  }

  @override
  Future<bool> requestAuthorizedOriginalDelete(List<String> uris) async {
    deletedUris.addAll(uris);
    return true;
  }

  @override
  Future<bool> checkFileReferenceExists(String target) async {
    return !deletedUris.contains(target);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test(
    'end-to-end: low memory/storage adaptation, permission revocation, SQLite consistency across restart, and background queueing',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      final ClutterDatabaseService db = await ClutterDatabaseService.open(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(db.close);

      final _EndToEndPlatformService platform = _EndToEndPlatformService(
        permissions: const DevicePermissionsStatus(
          sdkInt: 34,
          hasCamera: true,
          cameraState: PermissionAccessState.granted,
          mediaState: PermissionAccessState.selectedOnly,
          mediaImagesGranted: true,
          mediaVideoGranted: true,
        ),
        conditions: const DeviceConditions(
          sdkInt: 34,
          manufacturer: 'Google',
          model: 'Pixel',
          hasCamera: true,
          hasFlash: true,
          availableStorageBytes: 100 * 1024 * 1024, // < 250 MB low storage
          totalStorageBytes: 64 * 1024 * 1024 * 1024,
          availableMemoryBytes: 256 * 1024 * 1024,
          totalMemoryBytes: 4 * 1024 * 1024 * 1024,
          isLowMemory: true,
          batteryLevel: 12,
          isCharging: false,
          isPowerSaveMode: true,
        ),
      );

      final ProviderContainer container1 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          clutterDatabaseProvider.overrideWithValue(db),
          devicePlatformServiceProvider.overrideWithValue(platform),
        ],
      );

      await container1.read(deviceStatusProvider.notifier).refresh();
      final DeviceStatusState deviceState = container1.read(deviceStatusProvider);
      expect(deviceState.adaptation.reduceAnimations, isTrue);
      expect(deviceState.adaptation.limitHeavyMedia, isTrue);

      // Low memory/storage adapts gallery scan page size to 15.
      await container1.read(galleryScannerProvider.notifier).scanFirstPage();
      expect(platform.lastScanLimit, 15);
      final List<GalleryMediaItem> scanned =
          container1.read(galleryScannerProvider).items;
      expect(scanned, hasLength(1));

      // Configure settings & verify Protect Originals prevents deletion.
      await container1.read(appSettingsProvider.notifier).updateSettings(
            (AppSettings s) => s.copyWith(
              protectOriginals: true,
              chargingOnly: true,
              wifiOnly: true,
              compressionQuality: 85,
            ),
          );

      await container1
          .read(batchOptimizationProvider.notifier)
          .startBatch(scanned);
      expect(platform.deletedUris, isEmpty);
      expect(container1.read(processingHistoryProvider), hasLength(1));

      // Auto-queue a new photo and verify WorkManager constraints are passed.
      final GalleryMediaItem newPhoto = GalleryMediaItem(
        mediaId: 502,
        uri: 'content://media/external/images/media/502',
        displayName: 'IMG_NEW.jpg',
        mediaType: 'image',
        sizeBytes: 3000000,
        capturedAt: DateTime.utc(2026, 12, 31),
      );
      final bool queued = await container1
          .read(autoPhotoMonitorProvider.notifier)
          .handleDetectedPhoto(newPhoto);
      expect(queued, isTrue);
      expect(platform.enqueuedWork, hasLength(1));
      expect(platform.enqueuedWork.first['requiresCharging'], isTrue);
      expect(platform.enqueuedWork.first['requiresWifi'], isTrue);
      expect(platform.enqueuedWork.first['quality'], 85);

      // Simulate permission revocation on resume.
      platform.permissions = const DevicePermissionsStatus(
        sdkInt: 34,
        hasCamera: true,
        cameraState: PermissionAccessState.denied,
        mediaState: PermissionAccessState.denied,
        mediaImagesGranted: false,
        mediaVideoGranted: false,
      );
      await container1.read(deviceStatusProvider.notifier).refresh();
      expect(container1.read(deviceStatusProvider).cameraRevoked, isTrue);
      expect(container1.read(deviceStatusProvider).mediaRevoked, isTrue);

      container1.dispose();

      // Simulate app restart with a fresh ProviderContainer on the same DB & prefs.
      final ProviderContainer container2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          clutterDatabaseProvider.overrideWithValue(db),
          devicePlatformServiceProvider.overrideWithValue(platform),
        ],
      );
      addTearDown(container2.dispose);

      // Wait for microtask DB loads to complete.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(container2.read(appSettingsProvider).compressionQuality, 85);
      expect(container2.read(appSettingsProvider).chargingOnly, isTrue);

      final List<ProcessingRecord> restoredHistory =
          await db.getHistoryRecords();
      expect(restoredHistory, hasLength(1));

      final List<QueueJob> pendingJobs = await db.getPendingQueueJobs();
      expect(pendingJobs, hasLength(1));
      expect(pendingJobs.first.mediaId, 'media_502');

      final List<RecoveryEntry> recoveryEntries = await container2.read(
        managedRecoveryEntriesProvider.future,
      );
      expect(recoveryEntries, hasLength(1));
      expect(recoveryEntries.first.status, RecoveryStatus.available);

      // Verify SafeReplacementService blocks unverified removal.
      expect(
        SafeReplacementService.canRequestOriginalRemoval(
          replacementExplicitlyEnabled: true,
          optimizedResult: const AdaptiveCompressionResult(
            originalBytes: 1000,
            compressedBytes: 500,
            outputFormat: 'jpeg',
            width: 100,
            height: 100,
            preservedResolution: true,
            preservedTransparency: false,
            verified: false,
            skipped: false,
          ),
        ),
        isFalse,
      );
    },
  );
}
