import 'package:flutter/services.dart';

import '../models/device_status.dart';
import '../models/gallery_media_item.dart';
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
}
