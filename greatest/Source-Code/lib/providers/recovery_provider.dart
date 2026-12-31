import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gallery_media_item.dart';
import '../models/processing_record.dart';
import '../services/clutter_database_service.dart';
import '../services/device_platform_service.dart';
import 'device_provider.dart';
import 'processing_provider.dart';

enum RecoveryStatus {
  available,
  restored,
  permanentlyErased,
}

class RecoveryEntry {
  const RecoveryEntry({
    required this.id,
    required this.title,
    required this.operationType,
    required this.originalBytes,
    required this.processedBytes,
    required this.createdAt,
    required this.status,
    this.mediaUri,
    this.mediaType = 'image',
    this.originalPath,
    this.optimizedPath,
  });

  final String id;
  final String title;
  final String operationType;
  final int originalBytes;
  final int processedBytes;
  final DateTime createdAt;
  final RecoveryStatus status;
  final String? mediaUri;
  final String mediaType;
  final String? originalPath;
  final String? optimizedPath;

  GalleryMediaItem? toThumbnailItem() {
    final String? uri = mediaUri ?? originalPath;
    if (uri == null || !uri.startsWith('content://')) return null;
    final int parsedId = int.tryParse(uri.split('/').last) ?? 0;
    return GalleryMediaItem(
      mediaId: parsedId,
      uri: uri,
      displayName: title,
      mediaType: mediaType,
      sizeBytes: originalBytes,
      capturedAt: createdAt,
    );
  }
}

final managedRecoveryEntriesProvider = FutureProvider<List<RecoveryEntry>>((
  ref,
) async {
  final List<ProcessingRecord> history = ref.watch(processingHistoryProvider);
  final ClutterDatabaseService? db = ref.watch(clutterDatabaseProvider);
  final DevicePlatformService platform = ref.watch(
    devicePlatformServiceProvider,
  );

  if (db == null) {
    return history
        .map(
          (ProcessingRecord r) => RecoveryEntry(
            id: r.id,
            title: r.title,
            operationType: r.operationType,
            originalBytes: r.originalBytes,
            processedBytes: r.processedBytes,
            createdAt: r.createdAt,
            status: r.isRecovered
                ? RecoveryStatus.restored
                : (r.isRecoverable
                      ? RecoveryStatus.available
                      : RecoveryStatus.permanentlyErased),
          ),
        )
        .toList(growable: false);
  }

  final List<Map<String, Object?>> rows = await db.getManagedRecoveryEntries();
  final List<RecoveryEntry> entries = <RecoveryEntry>[];

  for (final Map<String, Object?> row in rows) {
    final bool isRecovered = (row['is_recovered'] as num?)?.toInt() == 1;
    final bool isRecoverable = (row['is_recoverable'] as num?)?.toInt() == 1;
    final String? mediaUri = row['media_uri'] as String?;
    final String? originalPath = row['original_path'] as String?;
    final String? checkTarget = originalPath ?? mediaUri;

    RecoveryStatus status;
    if (isRecovered) {
      status = RecoveryStatus.restored;
    } else if (!isRecoverable) {
      status = RecoveryStatus.permanentlyErased;
    } else if (checkTarget != null && checkTarget.isNotEmpty) {
      final bool exists = await platform.checkFileReferenceExists(checkTarget);
      status = exists
          ? RecoveryStatus.available
          : RecoveryStatus.permanentlyErased;
    } else {
      status = RecoveryStatus.permanentlyErased;
    }

    entries.add(
      RecoveryEntry(
        id: row['history_id'] as String,
        title: row['title'] as String,
        operationType: row['operation_type'] as String,
        originalBytes: (row['original_bytes'] as num).toInt(),
        processedBytes: (row['processed_bytes'] as num).toInt(),
        createdAt: DateTime.parse(row['created_at'] as String),
        status: status,
        mediaUri: mediaUri,
        mediaType: (row['media_type'] as String?) ?? 'image',
        originalPath: originalPath,
        optimizedPath: row['optimized_path'] as String?,
      ),
    );
  }

  return entries;
});
