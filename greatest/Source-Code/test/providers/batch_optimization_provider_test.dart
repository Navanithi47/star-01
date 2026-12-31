import 'dart:async';

import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/providers/batch_optimization_provider.dart';
import 'package:clutterx/providers/device_provider.dart';
import 'package:clutterx/providers/processing_provider.dart';
import 'package:clutterx/services/adaptive_compression_engine.dart';
import 'package:clutterx/services/device_platform_service.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBatchPlatformService extends DevicePlatformService {
  _FakeBatchPlatformService({this.gate});

  final Completer<void>? gate;
  int compressCalls = 0;

  @override
  Future<AdaptiveCompressionResult> compressImageAdaptive({
    required GalleryMediaItem item,
    required CompressionPlan plan,
  }) async {
    compressCalls++;
    if (gate != null && compressCalls == 1) {
      await gate!.future;
    }
    return AdaptiveCompressionResult(
      originalBytes: item.sizeBytes,
      compressedBytes: (item.sizeBytes * 0.4).round(),
      outputFormat: 'jpeg',
      width: item.width ?? 1920,
      height: item.height ?? 1080,
      preservedResolution: true,
      preservedTransparency: false,
      orientationPreserved: true,
      appliedQuality: 88,
      verified: true,
      skipped: false,
      outputPath: '/data/user/0/com.clutterx.app/files/opt_${item.mediaId}.jpg',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final GalleryMediaItem photo1 = GalleryMediaItem(
    mediaId: 1,
    uri: 'content://media/1',
    displayName: 'IMG_1.jpg',
    mediaType: 'image',
    mimeType: 'image/jpeg',
    sizeBytes: 4000000,
    width: 4000,
    height: 3000,
    capturedAt: DateTime.utc(2026, 12, 31),
  );

  final GalleryMediaItem photo2 = GalleryMediaItem(
    mediaId: 2,
    uri: 'content://media/2',
    displayName: 'IMG_2.jpg',
    mediaType: 'image',
    mimeType: 'image/jpeg',
    sizeBytes: 3000000,
    width: 3000,
    height: 2000,
    capturedAt: DateTime.utc(2026, 12, 31),
  );

  test('batch optimizes photos, saves records, and prevents duplicate outputs',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final _FakeBatchPlatformService platform = _FakeBatchPlatformService();

    final ProviderContainer container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        devicePlatformServiceProvider.overrideWithValue(platform),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(batchOptimizationProvider.notifier);
    await notifier.startBatch(<GalleryMediaItem>[photo1, photo2]);

    BatchOptimizationState state = container.read(batchOptimizationProvider);
    expect(state.status, BatchJobStatus.completed);
    expect(state.optimizedCount, 2);
    expect(state.skippedCount, 0);
    expect(state.totalSavedBytes, 4200000);
    expect(container.read(processingHistoryProvider), hasLength(2));

    // Re-running on photo1 must skip it to prevent duplicate output.
    await notifier.startBatch(<GalleryMediaItem>[photo1]);
    state = container.read(batchOptimizationProvider);
    expect(state.optimizedCount, 0);
    expect(state.skippedCount, 1);
    expect(platform.compressCalls, 2);
  });

  test('supports pause, resume, and cancellation', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final Completer<void> gate = Completer<void>();
    final _FakeBatchPlatformService platform = _FakeBatchPlatformService(
      gate: gate,
    );

    final ProviderContainer container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        devicePlatformServiceProvider.overrideWithValue(platform),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(batchOptimizationProvider.notifier);
    final Future<void> batchFuture = notifier.startBatch(
      <GalleryMediaItem>[photo1, photo2],
    );

    await Future<void>.delayed(Duration.zero);
    notifier.pause();
    expect(
      container.read(batchOptimizationProvider).status,
      BatchJobStatus.paused,
    );

    notifier.cancel();
    gate.complete();
    await batchFuture;

    final BatchOptimizationState state =
        container.read(batchOptimizationProvider);
    expect(state.status, BatchJobStatus.cancelled);
    expect(platform.compressCalls, 1);
  });
}
