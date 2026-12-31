/// Effective access state for an Android runtime permission.
enum PermissionAccessState {
  granted,
  selectedOnly,
  denied,
  permanentlyDeniedOrUnrequested,
  unavailable,
}

/// Snapshot of camera and version-appropriate media permissions.
class DevicePermissionsStatus {
  const DevicePermissionsStatus({
    required this.sdkInt,
    required this.hasCamera,
    required this.cameraState,
    required this.mediaState,
    required this.mediaImagesGranted,
    required this.mediaVideoGranted,
  });

  factory DevicePermissionsStatus.fallback() {
    return const DevicePermissionsStatus(
      sdkInt: 0,
      hasCamera: true,
      cameraState: PermissionAccessState.denied,
      mediaState: PermissionAccessState.denied,
      mediaImagesGranted: false,
      mediaVideoGranted: false,
    );
  }

  factory DevicePermissionsStatus.fromMap(Map<dynamic, dynamic> map) {
    return DevicePermissionsStatus(
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      hasCamera: map['hasCamera'] as bool? ?? false,
      cameraState: _parseState(map['cameraStatus'] as String?),
      mediaState: _parseState(map['mediaStatus'] as String?),
      mediaImagesGranted: map['mediaImagesGranted'] as bool? ?? false,
      mediaVideoGranted: map['mediaVideoGranted'] as bool? ?? false,
    );
  }

  final int sdkInt;
  final bool hasCamera;
  final PermissionAccessState cameraState;
  final PermissionAccessState mediaState;
  final bool mediaImagesGranted;
  final bool mediaVideoGranted;

  bool get isCameraGranted => cameraState == PermissionAccessState.granted;

  bool get hasAnyMediaAccess =>
      mediaState == PermissionAccessState.granted ||
      mediaState == PermissionAccessState.selectedOnly;

  bool get isSelectedMediaOnly =>
      mediaState == PermissionAccessState.selectedOnly;

  static PermissionAccessState _parseState(String? raw) {
    return switch (raw) {
      'granted' => PermissionAccessState.granted,
      'selectedOnly' => PermissionAccessState.selectedOnly,
      'denied' => PermissionAccessState.denied,
      'unavailable' => PermissionAccessState.unavailable,
      _ => PermissionAccessState.permanentlyDeniedOrUnrequested,
    };
  }
}

/// Snapshot of Android hardware capabilities, storage, memory, and battery.
class DeviceConditions {
  const DeviceConditions({
    required this.sdkInt,
    required this.manufacturer,
    required this.model,
    required this.hasCamera,
    required this.hasFlash,
    required this.availableStorageBytes,
    required this.totalStorageBytes,
    required this.availableMemoryBytes,
    required this.totalMemoryBytes,
    required this.isLowMemory,
    required this.batteryLevel,
    required this.isCharging,
    required this.isPowerSaveMode,
  });

  factory DeviceConditions.fallback() {
    return const DeviceConditions(
      sdkInt: 0,
      manufacturer: 'Generic',
      model: 'Device',
      hasCamera: true,
      hasFlash: false,
      availableStorageBytes: 4 * 1024 * 1024 * 1024,
      totalStorageBytes: 16 * 1024 * 1024 * 1024,
      availableMemoryBytes: 2 * 1024 * 1024 * 1024,
      totalMemoryBytes: 4 * 1024 * 1024 * 1024,
      isLowMemory: false,
      batteryLevel: 100,
      isCharging: false,
      isPowerSaveMode: false,
    );
  }

  factory DeviceConditions.fromMap(Map<dynamic, dynamic> map) {
    return DeviceConditions(
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      manufacturer: map['manufacturer'] as String? ?? 'Android',
      model: map['model'] as String? ?? 'Device',
      hasCamera: map['hasCamera'] as bool? ?? false,
      hasFlash: map['hasFlash'] as bool? ?? false,
      availableStorageBytes:
          (map['availableStorageBytes'] as num?)?.toInt() ?? 0,
      totalStorageBytes: (map['totalStorageBytes'] as num?)?.toInt() ?? 0,
      availableMemoryBytes:
          (map['availableMemoryBytes'] as num?)?.toInt() ?? 0,
      totalMemoryBytes: (map['totalMemoryBytes'] as num?)?.toInt() ?? 0,
      isLowMemory: map['isLowMemory'] as bool? ?? false,
      batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? -1,
      isCharging: map['isCharging'] as bool? ?? false,
      isPowerSaveMode: map['isPowerSaveMode'] as bool? ?? false,
    );
  }

  final int sdkInt;
  final String manufacturer;
  final String model;
  final bool hasCamera;
  final bool hasFlash;
  final int availableStorageBytes;
  final int totalStorageBytes;
  final int availableMemoryBytes;
  final int totalMemoryBytes;
  final bool isLowMemory;
  final int batteryLevel;
  final bool isCharging;
  final bool isPowerSaveMode;

  static const int lowStorageThresholdBytes = 250 * 1024 * 1024;

  bool get isLowStorage =>
      totalStorageBytes > 0 && availableStorageBytes < lowStorageThresholdBytes;

  bool get isLowBattery =>
      batteryLevel >= 0 && batteryLevel <= 15 && !isCharging;

  DeviceAdaptation get adaptation {
    final bool reduceAnimations = isPowerSaveMode || isLowMemory || isLowBattery;
    final bool limitHeavyMedia = isLowStorage || isLowMemory;
    return DeviceAdaptation(
      reduceAnimations: reduceAnimations,
      limitHeavyMedia: limitHeavyMedia,
    );
  }
}

/// Safe runtime behavior adaptations derived from [DeviceConditions].
class DeviceAdaptation {
  const DeviceAdaptation({
    required this.reduceAnimations,
    required this.limitHeavyMedia,
  });

  final bool reduceAnimations;
  final bool limitHeavyMedia;
}
