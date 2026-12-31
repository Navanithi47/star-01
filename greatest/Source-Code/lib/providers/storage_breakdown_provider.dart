import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/processing_record.dart';
import '../services/storage_calculator.dart';
import 'device_provider.dart';
import 'processing_provider.dart';

final mediaStorageSummaryProvider = FutureProvider<MediaStorageSummary>((ref) {
  ref.watch(processingHistoryProvider);
  final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
  if (!deviceStatus.permissions.hasAnyMediaAccess) {
    return MediaStorageSummary.empty();
  }
  return ref.watch(devicePlatformServiceProvider).getMediaStorageSummary();
});

final storageBreakdownProvider = Provider<StorageBreakdown>((ref) {
  final MediaStorageSummary summary = ref
      .watch(mediaStorageSummaryProvider)
      .maybeWhen(
        data: (MediaStorageSummary data) => data,
        orElse: MediaStorageSummary.empty,
      );
  final List<ProcessingRecord> records = ref.watch(processingHistoryProvider);

  return StorageCalculator.calculate(
    mediaSummary: summary,
    records: records,
  );
});
