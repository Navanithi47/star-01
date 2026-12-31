import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/device_status.dart';
import '../../providers/device_provider.dart';
import '../../widgets/empty_state.dart';

/// Camera capture readiness screen integrated with runtime permission state.
class CameraCaptureScreen extends ConsumerWidget {
  const CameraCaptureScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final DevicePermissionsStatus permissions = deviceStatus.permissions;

    return Scaffold(
      appBar: AppBar(title: const Text('Camera')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          if (!permissions.hasCamera)
            const EmptyState(
              icon: Icons.no_photography_outlined,
              title: 'No camera detected',
              message:
                  'This device does not report camera hardware. You can still '
                  'optimize existing media in Gallery Optimizer.',
            )
          else if (!permissions.isCameraGranted)
            EmptyState(
              icon: Icons.photo_camera_outlined,
              title: deviceStatus.cameraRevoked
                  ? 'Camera permission revoked'
                  : 'Camera permission needed',
              message:
                  'Allow camera access to capture items or compress photos '
                  'directly from ClutterX.',
              action: FilledButton.icon(
                onPressed: () async {
                  final DevicePermissionsStatus updated = await ref
                      .read(deviceStatusProvider.notifier)
                      .requestCamera();
                  if (!updated.isCameraGranted &&
                      updated.cameraState ==
                          PermissionAccessState
                              .permanentlyDeniedOrUnrequested) {
                    await ref
                        .read(deviceStatusProvider.notifier)
                        .openAppSettings();
                  }
                },
                icon: const Icon(Icons.lock_open_outlined),
                label: const Text('Enable Camera'),
              ),
            )
          else
            EmptyState(
              icon: Icons.camera_alt_outlined,
              title: 'Camera ready',
              message:
                  'Camera permission is granted (${deviceStatus.conditions.manufacturer} ${deviceStatus.conditions.model}). '
                  'Flash ${deviceStatus.conditions.hasFlash ? 'available' : 'unavailable'}.',
              action: FilledButton.icon(
                onPressed: () =>
                    ref.read(deviceStatusProvider.notifier).openAppSettings(),
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Manage Permission'),
              ),
            ),
        ],
      ),
    );
  }
}
