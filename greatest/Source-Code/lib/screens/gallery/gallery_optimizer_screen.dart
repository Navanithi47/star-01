import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/device_status.dart';
import '../../providers/device_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stat_card.dart';

/// Gallery Optimizer screen respecting Android 14+ selected-media access.
class GalleryOptimizerScreen extends ConsumerWidget {
  const GalleryOptimizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final DevicePermissionsStatus permissions = deviceStatus.permissions;
    final DeviceConditions conditions = deviceStatus.conditions;

    return Scaffold(
      appBar: AppBar(title: const Text('Gallery Optimizer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  label: 'Available storage',
                  value: AppFormatters.bytes(conditions.availableStorageBytes),
                  icon: Icons.storage_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Access mode',
                  value: permissions.isSelectedMediaOnly
                      ? 'Selected'
                      : (permissions.hasAnyMediaAccess ? 'Full' : 'Locked'),
                  icon: Icons.photo_library_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!permissions.hasAnyMediaAccess)
            EmptyState(
              icon: Icons.photo_library_outlined,
              title: deviceStatus.mediaRevoked
                  ? 'Media permission revoked'
                  : 'Gallery access required',
              message:
                  'Grant access to photos and videos (or choose selected media '
                  'on Android 14+) to scan for optimization opportunities.',
              action: FilledButton.icon(
                onPressed: () async {
                  final DevicePermissionsStatus updated = await ref
                      .read(deviceStatusProvider.notifier)
                      .requestMedia();
                  if (!updated.hasAnyMediaAccess &&
                      updated.mediaState ==
                          PermissionAccessState
                              .permanentlyDeniedOrUnrequested) {
                    await ref
                        .read(deviceStatusProvider.notifier)
                        .openAppSettings();
                  }
                },
                icon: const Icon(Icons.perm_media_outlined),
                label: const Text('Grant Media Access'),
              ),
            )
          else
            EmptyState(
              icon: Icons.auto_awesome_outlined,
              title: permissions.isSelectedMediaOnly
                  ? 'Selected media ready'
                  : 'Gallery access active',
              message: permissions.isSelectedMediaOnly
                  ? 'Android 14+ selected-media mode is active. Tap below to '
                        'add more photos or videos.'
                  : 'Your device gallery is ready for duplicate & large-file '
                        'optimization.',
              action: FilledButton.icon(
                onPressed: () =>
                    ref.read(deviceStatusProvider.notifier).requestMedia(),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  permissions.isSelectedMediaOnly
                      ? 'Select more media'
                      : 'Refresh media access',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
