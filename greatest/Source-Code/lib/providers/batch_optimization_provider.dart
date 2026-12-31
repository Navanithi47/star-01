import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/gallery_media_item.dart';
import '../models/processing_record.dart';
import '../models/sqlite_models.dart';
import '../services/adaptive_compression_engine.dart';
import '../services/clutter_database_service.dart';
import '../services/device_platform_service.dart';
import '../services/safe_replacement_service.dart';
import 'app_settings_provider.dart';
import 'auto_photo_provider.dart';
import 'device_provider.dart';
import 'processing_provider.dart';

enum BatchJobStatus { idle, running, paused, completed, cancelled }

class BatchOptimizationState {
  const BatchOptimizationState({
    this.status = BatchJobStatus.idle,
    this.totalCount = 0,
    this.processedCount = 0,
    this.optimizedCount = 0,
    this.skippedCount = 0,
    this.totalSavedBytes = 0,
    this.currentItemName,
    this.optimizedUris = const <String>{},
  });

  final BatchJobStatus status;
  final int totalCount;
  final int processedCount;
  final int optimizedCount;
  final int skippedCount;
  final int totalSavedBytes;
  final String? currentItemName;
  final Set<String> optimizedUris;

  bool get isActive =>
      status == BatchJobStatus.running || status == BatchJobStatus.paused;

  double get progress =>
      totalCount > 0 ? (processedCount / totalCount).clamp(0.0, 1.0) : 0.0;

  BatchOptimizationState copyWith({
    BatchJobStatus? status,
    int? totalCount,
    int? processedCount,
    int? optimizedCount,
    int? skippedCount,
    int? totalSavedBytes,
    String? currentItemName,
    bool clearCurrentItem = false,
    Set<String>? optimizedUris,
  }) {
    return BatchOptimizationState(
      status: status ?? this.status,
      totalCount: totalCount ?? this.totalCount,
      processedCount: processedCount ?? this.processedCount,
      optimizedCount: optimizedCount ?? this.optimizedCount,
      skippedCount: skippedCount ?? this.skippedCount,
      totalSavedBytes: totalSavedBytes ?? this.totalSavedBytes,
      currentItemName: clearCurrentItem
          ? null
          : (currentItemName ?? this.currentItemName),
      optimizedUris: optimizedUris ?? this.optimizedUris,
    );
  }
}

final batchOptimizationProvider =
    NotifierProvider<BatchOptimizationNotifier, BatchOptimizationState>(
      BatchOptimizationNotifier.new,
    );

/// Executes batch optimization of existing gallery photos with progress,
/// pause/resume, cancellation, and duplicate-output prevention.
class BatchOptimizationNotifier extends Notifier<BatchOptimizationState> {
  bool _pauseRequested = false;
  bool _cancelRequested = false;
  Completer<void>? _pauseCompleter;

  @override
  BatchOptimizationState build() => const BatchOptimizationState();

  Future<void> startBatch(List<GalleryMediaItem> items) async {
    final List<GalleryMediaItem> photos = items
        .where((GalleryMediaItem item) => !item.isVideo)
        .toList(growable: false);
    if (photos.isEmpty || state.isActive) return;

    _pauseRequested = false;
    _cancelRequested = false;
    _pauseCompleter = null;

    final DevicePlatformService platform = ref.read(
      devicePlatformServiceProvider,
    );
    final ClutterDatabaseService? db = ref.read(clutterDatabaseProvider);
    final bool limitHeavyMedia = ref
        .read(deviceStatusProvider)
        .adaptation
        .limitHeavyMedia;

    final Set<String> seenOptimized = Set<String>.from(state.optimizedUris);
    int processed = 0;
    int optimized = 0;
    int skipped = 0;
    int savedBytes = 0;

    state = state.copyWith(
      status: BatchJobStatus.running,
      totalCount: photos.length,
      processedCount: 0,
      optimizedCount: 0,
      skippedCount: 0,
      totalSavedBytes: 0,
      clearCurrentItem: true,
    );

    for (final GalleryMediaItem item in photos) {
      if (_cancelRequested) {
        state = state.copyWith(
          status: BatchJobStatus.cancelled,
          clearCurrentItem: true,
        );
        return;
      }

      if (_pauseRequested) {
        _pauseCompleter ??= Completer<void>();
        state = state.copyWith(status: BatchJobStatus.paused);
        await _pauseCompleter!.future;
        _pauseCompleter = null;
        if (_cancelRequested) {
          state = state.copyWith(
            status: BatchJobStatus.cancelled,
            clearCurrentItem: true,
          );
          return;
        }
        state = state.copyWith(status: BatchJobStatus.running);
      }

      state = state.copyWith(currentItemName: item.displayName);

      final AppSettings settings = ref.read(appSettingsProvider);

      // Prevent duplicate outputs or excluded-folder processing.
      if (seenOptimized.contains(item.uri) ||
          settings.isFolderExcluded(
            bucketName: item.bucketName,
            relativePath: item.relativePath,
          )) {
        processed++;
        skipped++;
        state = state.copyWith(
          processedCount: processed,
          skippedCount: skipped,
        );
        continue;
      }

      final CompressionPlan plan = AdaptiveCompressionEngine.plan(
        item: item,
        limitHeavyMedia: limitHeavyMedia,
        smartSpaceSaver: settings.smartSpaceSaver,
        qualityOverride: settings.compressionQuality,
      );
      final AdaptiveCompressionResult result = await platform
          .compressImageAdaptive(item: item, plan: plan);

      if (!result.skipped && result.verified && result.savedBytes > 0) {
        seenOptimized.add(item.uri);
        optimized++;
        savedBytes += result.savedBytes;

        final DateTime now = DateTime.now();
        final String mediaKey = 'media_${item.mediaId}';
        if (db != null) {
          await db.upsertMediaWithOriginalRef(
            media: MediaMetadata(
              id: mediaKey,
              uri: item.uri,
              displayName: item.displayName,
              mediaType: item.mediaType,
              mimeType: item.mimeType,
              sizeBytes: item.sizeBytes,
              width: item.width,
              height: item.height,
              capturedAt: item.capturedAt,
              updatedAt: now,
            ),
            originalRef: FileReference(
              id: 'orig_${item.mediaId}',
              mediaId: mediaKey,
              role: 'original',
              filePath: item.uri,
              fileSizeBytes: item.sizeBytes,
              createdAt: now,
            ),
          );
        }

        await ref.read(processingHistoryProvider.notifier).addRecord(
              ProcessingRecord(
                id: const Uuid().v4(),
                title: item.displayName,
                operationType: 'Batch Optimize (${result.outputFormat})',
                originalBytes: result.originalBytes,
                processedBytes: result.compressedBytes,
                isRecoverable: true,
                createdAt: now,
                updatedAt: now,
              ),
            );

        // Only request Android-authorized deletion if explicit replacement is enabled
        // (Protect Originals is off) and the optimized copy passed full verification.
        final bool replaceEnabled =
            !settings.protectOriginals || ref.read(replaceOriginalsProvider);
        if (SafeReplacementService.canRequestOriginalRemoval(
          replacementExplicitlyEnabled: replaceEnabled,
          optimizedResult: result,
        )) {
          await platform.requestAuthorizedOriginalDelete(<String>[item.uri]);
        }
      } else {
        skipped++;
      }

      processed++;
      state = state.copyWith(
        processedCount: processed,
        optimizedCount: optimized,
        skippedCount: skipped,
        totalSavedBytes: savedBytes,
        optimizedUris: Set<String>.from(seenOptimized),
      );
    }

    state = state.copyWith(
      status: BatchJobStatus.completed,
      clearCurrentItem: true,
      optimizedUris: Set<String>.from(seenOptimized),
    );
  }

  void pause() {
    if (state.status == BatchJobStatus.running) {
      _pauseRequested = true;
      state = state.copyWith(status: BatchJobStatus.paused);
    }
  }

  void resume() {
    if (state.status == BatchJobStatus.paused) {
      _pauseRequested = false;
      _pauseCompleter?.complete();
      state = state.copyWith(status: BatchJobStatus.running);
    }
  }

  void cancel() {
    _cancelRequested = true;
    _pauseRequested = false;
    _pauseCompleter?.complete();
    state = state.copyWith(
      status: BatchJobStatus.cancelled,
      clearCurrentItem: true,
    );
  }
}
