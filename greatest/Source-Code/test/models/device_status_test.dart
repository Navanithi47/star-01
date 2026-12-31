import 'package:clutterx/models/device_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DevicePermissionsStatus', () {
    test('parses Android 14+ selected-media access', () {
      final DevicePermissionsStatus status = DevicePermissionsStatus.fromMap(
        <String, dynamic>{
          'sdkInt': 34,
          'hasCamera': true,
          'cameraStatus': 'granted',
          'mediaStatus': 'selectedOnly',
          'mediaImagesGranted': true,
          'mediaVideoGranted': true,
        },
      );

      expect(status.isCameraGranted, isTrue);
      expect(status.isSelectedMediaOnly, isTrue);
      expect(status.hasAnyMediaAccess, isTrue);
    });

    test('parses denied and unavailable permissions', () {
      final DevicePermissionsStatus status = DevicePermissionsStatus.fromMap(
        <String, dynamic>{
          'sdkInt': 33,
          'hasCamera': false,
          'cameraStatus': 'unavailable',
          'mediaStatus': 'denied',
          'mediaImagesGranted': false,
          'mediaVideoGranted': false,
        },
      );

      expect(status.hasCamera, isFalse);
      expect(status.cameraState, PermissionAccessState.unavailable);
      expect(status.hasAnyMediaAccess, isFalse);
    });
  });

  group('DeviceConditions', () {
    test('adapts safely under low storage, low memory, and power save mode', () {
      final DeviceConditions conditions = DeviceConditions.fromMap(
        <String, dynamic>{
          'sdkInt': 34,
          'manufacturer': 'Google',
          'model': 'Pixel',
          'hasCamera': true,
          'hasFlash': true,
          'availableStorageBytes': 100 * 1024 * 1024,
          'totalStorageBytes': 64 * 1024 * 1024 * 1024,
          'availableMemoryBytes': 300 * 1024 * 1024,
          'totalMemoryBytes': 4 * 1024 * 1024 * 1024,
          'isLowMemory': true,
          'batteryLevel': 12,
          'isCharging': false,
          'isPowerSaveMode': true,
        },
      );

      expect(conditions.isLowStorage, isTrue);
      expect(conditions.isLowBattery, isTrue);
      expect(conditions.adaptation.reduceAnimations, isTrue);
      expect(conditions.adaptation.limitHeavyMedia, isTrue);
    });
  });
}
