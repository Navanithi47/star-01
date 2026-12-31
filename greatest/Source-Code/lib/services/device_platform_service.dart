import 'package:flutter/services.dart';

import '../models/device_status.dart';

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
}
