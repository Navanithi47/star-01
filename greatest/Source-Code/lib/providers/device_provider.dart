import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/device_status.dart';
import '../services/device_platform_service.dart';

final devicePlatformServiceProvider = Provider<DevicePlatformService>((ref) {
  return const DevicePlatformService();
});

class DeviceStatusState {
  const DeviceStatusState({
    required this.permissions,
    required this.conditions,
    this.cameraRevoked = false,
    this.mediaRevoked = false,
  });

  factory DeviceStatusState.initial() {
    return DeviceStatusState(
      permissions: DevicePermissionsStatus.fallback(),
      conditions: DeviceConditions.fallback(),
    );
  }

  final DevicePermissionsStatus permissions;
  final DeviceConditions conditions;
  final bool cameraRevoked;
  final bool mediaRevoked;

  DeviceAdaptation get adaptation => conditions.adaptation;
}

final deviceStatusProvider =
    NotifierProvider<DeviceStatusNotifier, DeviceStatusState>(
      DeviceStatusNotifier.new,
    );

class DeviceStatusNotifier extends Notifier<DeviceStatusState> {
  late final DevicePlatformService _platform;

  @override
  DeviceStatusState build() {
    _platform = ref.watch(devicePlatformServiceProvider);
    Future<void>.microtask(refresh);
    return DeviceStatusState.initial();
  }

  Future<void> refresh() async {
    final DevicePermissionsStatus previous = state.permissions;
    final DevicePermissionsStatus permissions = await _platform
        .getPermissionsStatus();
    if (!ref.mounted) return;
    final DeviceConditions conditions = await _platform.getDeviceConditions();
    if (!ref.mounted) return;

    state = DeviceStatusState(
      permissions: permissions,
      conditions: conditions,
      cameraRevoked: previous.isCameraGranted && !permissions.isCameraGranted,
      mediaRevoked: previous.hasAnyMediaAccess && !permissions.hasAnyMediaAccess,
    );
  }

  Future<DevicePermissionsStatus> requestCamera() async {
    final DevicePermissionsStatus permissions = await _platform
        .requestCameraPermission();
    state = DeviceStatusState(
      permissions: permissions,
      conditions: state.conditions,
      cameraRevoked: false,
      mediaRevoked: state.mediaRevoked,
    );
    return permissions;
  }

  Future<DevicePermissionsStatus> requestMedia() async {
    final DevicePermissionsStatus permissions = await _platform
        .requestMediaPermission();
    state = DeviceStatusState(
      permissions: permissions,
      conditions: state.conditions,
      cameraRevoked: state.cameraRevoked,
      mediaRevoked: false,
    );
    return permissions;
  }

  Future<void> openAppSettings() => _platform.openAppSettings();
}
