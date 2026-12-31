import 'package:flutter/services.dart';

import '../models/device_status.dart';
import '../models/gallery_media_item.dart';
import 'adaptive_compression_engine.dart';
import 'compression_verifier.dart';
import 'storage_calculator.dart';

/// Platform bridge to Android runtime permissions and device health telemetry.
class DevicePlatformService {
  const DevicePlatformService();

  static const MethodChannel _channel = MethodChannel(
    'com.clutterx.app/device_platform',
  );

  Future<DevicePermissionsStatus> getPermissionsStatus() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getPermissionsStatus');
      if (raw == null) return DevicePermissionsStatus.fallback();
      return DevicePermissionsStatus.fromMap(raw);
    } on MissingPluginException {
      return DevicePermissionsStatus.fallback();
    } on PlatformException {
      return DevicePermissionsStatus.fallback();
    }
  }

  Future<DevicePermissionsStatus> requestCameraPermission() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('requestCameraPermission');
      if (raw == null) return DevicePermissionsStatus.fallback();
      return DevicePermissionsStatus.fromMap(raw);
    } on MissingPluginException {
      return DevicePermissionsStatus.fallback();
    } on PlatformException {
      return DevicePermissionsStatus.fallback();
    }
  }

  Future<DevicePermissionsStatus> requestMediaPermission() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('requestMediaPermission');
      if (raw == null) return DevicePermissionsStatus.fallback();
      return DevicePermissionsStatus.fromMap(raw);
    } on MissingPluginException {
      return DevicePermissionsStatus.fallback();
    } on PlatformException {
      return DevicePermissionsStatus.fallback();
    }
  }

  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } on MissingPluginException {
      // No-op on non-Android platforms or widget tests.
    } on PlatformException {
      // Ignore if settings activity cannot be opened.
    }
  }

  Future<DeviceConditions> getDeviceConditions() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getDeviceConditions');
      if (raw == null) return DeviceConditions.fallback();
      return DeviceConditions.fromMap(raw);
    } on MissingPluginException {
      return DeviceConditions.fallback();
    } on PlatformException {
      return DeviceConditions.fallback();
    }
  }

  Future<GalleryScanPage> scanGalleryMedia({
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>(
            'scanGalleryMedia',
            <String, Object?>{'limit': limit, 'offset': offset},
          );
      if (raw == null) return GalleryScanPage.empty();
      return GalleryScanPage.fromMap(raw);
    } on MissingPluginException {
      return GalleryScanPage.empty();
    } on PlatformException {
      return GalleryScanPage.empty();
    }
  }

  Future<Uint8List?> loadMediaThumbnail({
    required String uri,
    required int mediaId,
    required String mediaType,
    int width = 200,
    int height = 200,
  }) async {
    try {
      return await _channel.invokeMethod<Uint8List>(
        'loadMediaThumbnail',
        <String, Object?>{
          'uri': uri,
          'mediaId': mediaId,
          'mediaType': mediaType,
          'width': width,
          'height': height,
        },
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<MediaStorageSummary> getMediaStorageSummary() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getMediaStorageSummary');
      if (raw == null) return MediaStorageSummary.empty();
      return MediaStorageSummary.fromMap(raw);
    } on MissingPluginException {
      return MediaStorageSummary.empty();
    } on PlatformException {
      return MediaStorageSummary.empty();
    }
  }

  Future<AdaptiveCompressionResult> compressImageAdaptive({
    required GalleryMediaItem item,
    required CompressionPlan plan,
  }) async {
    if (plan.shouldSkip) {
      return AdaptiveCompressionResult(
        originalBytes: item.sizeBytes,
        compressedBytes: item.sizeBytes,
        outputFormat: 'original',
        width: item.width ?? 0,
        height: item.height ?? 0,
        preservedResolution: true,
        preservedTransparency: true,
        skipped: true,
        reason: plan.reason,
      );
    }

    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>(
            'compressImageAdaptive',
            <String, Object?>{
              'uri': item.uri,
              'mediaId': item.mediaId,
              'targetFormat': plan.targetFormat,
              'quality': plan.quality,
              'maxDimension': plan.maxDimension,
              'originalBytes': item.sizeBytes,
            },
          );
      if (raw == null) {
        return AdaptiveCompressionResult(
          originalBytes: item.sizeBytes,
          compressedBytes: item.sizeBytes,
          outputFormat: 'original',
          width: item.width ?? 0,
          height: item.height ?? 0,
          preservedResolution: true,
          preservedTransparency: true,
          skipped: true,
          reason: 'Platform compression unavailable.',
        );
      }
      final AdaptiveCompressionResult rawResult =
          AdaptiveCompressionResult.fromMap(raw);
      final CompressionVerificationReport report = CompressionVerifier.verify(
        source: item,
        plan: plan,
        result: rawResult,
      );
      if (!report.passed) {
        return AdaptiveCompressionResult(
          originalBytes: item.sizeBytes,
          compressedBytes: item.sizeBytes,
          outputFormat: 'original',
          width: item.width ?? 0,
          height: item.height ?? 0,
          preservedResolution: true,
          preservedTransparency: true,
          verified: false,
          skipped: true,
          reason: report.failureReason,
        );
      }
      return rawResult;
    } on MissingPluginException {
      return AdaptiveCompressionResult(
        originalBytes: item.sizeBytes,
        compressedBytes: item.sizeBytes,
        outputFormat: 'original',
        width: item.width ?? 0,
        height: item.height ?? 0,
        preservedResolution: true,
        preservedTransparency: true,
        skipped: true,
        reason: 'Compression requires Android device.',
      );
    } on PlatformException catch (e) {
      return AdaptiveCompressionResult(
        originalBytes: item.sizeBytes,
        compressedBytes: item.sizeBytes,
        outputFormat: 'original',
        width: item.width ?? 0,
        height: item.height ?? 0,
        preservedResolution: true,
        preservedTransparency: true,
        skipped: true,
        reason: e.message ?? 'Compression failed.',
      );
    }
  }

  Future<AdaptiveCompressionResult> compressCapturedFile({
    required String filePath,
    required int originalBytes,
    int quality = 88,
    int? maxDimension,
  }) async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>(
            'compressCapturedFile',
            <String, Object?>{
              'filePath': filePath,
              'quality': quality,
              'maxDimension': maxDimension,
            },
          );
      if (raw == null) {
        return AdaptiveCompressionResult(
          originalBytes: originalBytes,
          compressedBytes: originalBytes,
          outputFormat: 'original',
          width: 0,
          height: 0,
          preservedResolution: true,
          preservedTransparency: false,
          verified: false,
          skipped: true,
          outputPath: filePath,
          reason: 'Platform capture compression unavailable; original kept.',
        );
      }
      return AdaptiveCompressionResult.fromMap(raw);
    } on MissingPluginException {
      return AdaptiveCompressionResult(
        originalBytes: originalBytes,
        compressedBytes: originalBytes,
        outputFormat: 'original',
        width: 0,
        height: 0,
        preservedResolution: true,
        preservedTransparency: false,
        verified: false,
        skipped: true,
        outputPath: filePath,
        reason: 'Capture compression requires Android device.',
      );
    } on PlatformException catch (e) {
      return AdaptiveCompressionResult(
        originalBytes: originalBytes,
        compressedBytes: originalBytes,
        outputFormat: 'original',
        width: 0,
        height: 0,
        preservedResolution: true,
        preservedTransparency: false,
        verified: false,
        skipped: true,
        outputPath: filePath,
        reason: e.message ?? 'Capture compression failed.',
      );
    }
  }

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
    try {
      final bool? enqueued = await _channel.invokeMethod<bool>(
        'enqueueBackgroundCompression',
        <String, Object?>{
          'jobId': jobId,
          'mediaId': mediaId,
          'uri': uri,
          'title': title,
          'quality': quality,
          'maxDimension': maxDimension ?? 0,
          'originalBytes': originalBytes,
          'requiresCharging': requiresCharging,
          'requiresWifi': requiresWifi,
        },
      );
      return enqueued ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> cancelBackgroundCompression(int mediaId) async {
    try {
      await _channel.invokeMethod<bool>(
        'cancelBackgroundCompression',
        <String, Object?>{'mediaId': mediaId},
      );
    } on MissingPluginException {
      // No-op on non-Android platforms or tests.
    } on PlatformException {
      // Ignore.
    }
  }

  Future<Map<String, int>> getBackgroundWorkStatus() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getBackgroundWorkStatus');
      if (raw == null) return const <String, int>{'queued': 0, 'running': 0};
      return <String, int>{
        'queued': (raw['queued'] as num?)?.toInt() ?? 0,
        'running': (raw['running'] as num?)?.toInt() ?? 0,
      };
    } on MissingPluginException {
      return const <String, int>{'queued': 0, 'running': 0};
    } on PlatformException {
      return const <String, int>{'queued': 0, 'running': 0};
    }
  }

  /// Requests OS-authorized deletion via Android 11+ MediaStore.createDeleteRequest.
  Future<bool> requestAuthorizedOriginalDelete(List<String> uris) async {
    if (uris.isEmpty) return false;
    try {
      final bool? approved = await _channel.invokeMethod<bool>(
        'requestAuthorizedOriginalDelete',
        <String, Object?>{'uris': uris},
      );
      return approved ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Verifies whether a content:// URI or local file path is still exposed by Android.
  Future<bool> checkFileReferenceExists(String target) async {
    if (target.trim().isEmpty) return false;
    try {
      final bool? exists = await _channel.invokeMethod<bool>(
        'checkFileReferenceExists',
        <String, Object?>{'target': target},
      );
      return exists ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
