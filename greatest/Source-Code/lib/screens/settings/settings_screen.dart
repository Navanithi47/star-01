import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../models/app_settings.dart';
import '../../models/device_status.dart';
import '../../providers/app_settings_provider.dart';
import '../../providers/auto_photo_provider.dart';
import '../../providers/backend_sync_provider.dart';
import '../../providers/clutter_providers.dart';
import '../../providers/device_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/confirm_dialog.dart';

/// App preferences, local data actions, and about information.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final BackendSyncState syncState = ref.watch(backendSyncProvider);
    final AutoPhotoMonitorState autoPhotoState = ref.watch(
      autoPhotoMonitorProvider,
    );
    final AppSettings appSettings = ref.watch(appSettingsProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Appearance',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Theme mode', style: textTheme.bodyLarge),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          icon: Icon(Icons.smartphone),
                          label: Text('System'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined),
                          label: Text('Light'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined),
                          label: Text('Dark'),
                        ),
                      ],
                      selected: <ThemeMode>{themeMode},
                      onSelectionChanged: (Set<ThemeMode> selection) {
                        ref
                            .read(themeModeProvider.notifier)
                            .setMode(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Local data',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.restart_alt),
                  title: const Text('Restore sample items'),
                  subtitle: const Text(
                    'Replace the current list with starter data.',
                  ),
                  onTap: () => _restoreSamples(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('Clear all items'),
                  subtitle: const Text(
                    'Remove every item stored on this device.',
                  ),
                  onTap: () => _confirmClearAll(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Permissions & device',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Camera access'),
                  subtitle: Text(_cameraSubtitle(deviceStatus)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _handleCameraTap(context, ref, deviceStatus),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Photos & videos'),
                  subtitle: Text(_mediaSubtitle(deviceStatus)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _handleMediaTap(context, ref, deviceStatus),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.memory_outlined),
                  title: const Text('Device health & adaptation'),
                  subtitle: Text(_deviceHealthSubtitle(deviceStatus)),
                  trailing: IconButton(
                    tooltip: 'Refresh device status',
                    icon: const Icon(Icons.refresh),
                    onPressed: () =>
                        ref.read(deviceStatusProvider.notifier).refresh(),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Auto-queue new photos'),
                  subtitle: Text(
                    autoPhotoState.queuedUris.isEmpty
                        ? 'Detect new gallery photos via MediaStore'
                        : '${autoPhotoState.queuedUris.length} new photos queued',
                  ),
                  value: autoPhotoState.enabled,
                  onChanged: (bool value) {
                    ref
                        .read(autoPhotoMonitorProvider.notifier)
                        .setEnabled(value);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.verified_user_outlined),
                  title: const Text('Protect Originals'),
                  subtitle: const Text(
                    'Keep original photos in Recovery. Disable only to request Android-authorized replacement.',
                  ),
                  value: appSettings.protectOriginals,
                  onChanged: (bool value) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .updateSettings(
                          (AppSettings s) =>
                              s.copyWith(protectOriginals: value),
                        );
                    ref
                        .read(replaceOriginalsProvider.notifier)
                        .setEnabled(!value);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.auto_fix_high_outlined),
                  title: const Text('Smart Space Saver'),
                  subtitle: const Text(
                    'Automatically adapt compression to photo characteristics.',
                  ),
                  value: appSettings.smartSpaceSaver,
                  onChanged: (bool value) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .updateSettings(
                          (AppSettings s) => s.copyWith(smartSpaceSaver: value),
                        );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.camera_alt_outlined),
                  title: const Text('ClutterX Camera'),
                  subtitle: const Text(
                    'Optimize and verify photos captured inside ClutterX.',
                  ),
                  value: appSettings.clutterxCameraEnabled,
                  onChanged: (bool value) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .updateSettings(
                          (AppSettings s) =>
                              s.copyWith(clutterxCameraEnabled: value),
                        );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.photo_library_outlined),
                  title: const Text('Old-gallery optimization'),
                  subtitle: const Text(
                    'Include older gallery items during batch optimization.',
                  ),
                  value: appSettings.oldGalleryOptimization,
                  onChanged: (bool value) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .updateSettings(
                          (AppSettings s) =>
                              s.copyWith(oldGalleryOptimization: value),
                        );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.wifi),
                  title: const Text('Wi-Fi only'),
                  subtitle: const Text(
                    'Restrict background sync and metered tasks to Wi-Fi.',
                  ),
                  value: appSettings.wifiOnly,
                  onChanged: (bool value) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .updateSettings(
                          (AppSettings s) => s.copyWith(wifiOnly: value),
                        );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.battery_charging_full),
                  title: const Text('Charging only'),
                  subtitle: const Text(
                    'Run background WorkManager optimization while charging.',
                  ),
                  value: appSettings.chargingOnly,
                  onChanged: (bool value) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .updateSettings(
                          (AppSettings s) => s.copyWith(chargingOnly: value),
                        );
                  },
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text('Compression quality'),
                          Text('${appSettings.compressionQuality}%'),
                        ],
                      ),
                      Slider(
                        value: appSettings.compressionQuality.toDouble(),
                        min: 65,
                        max: 95,
                        divisions: 6,
                        label: '${appSettings.compressionQuality}%',
                        onChanged: (double value) {
                          ref
                              .read(appSettingsProvider.notifier)
                              .updateSettings(
                                (AppSettings s) => s.copyWith(
                                  compressionQuality: value.round(),
                                ),
                              );
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.folder_off_outlined),
                  title: const Text('Excluded folders'),
                  subtitle: Text(
                    appSettings.excludedFolders.isEmpty
                        ? 'None excluded'
                        : appSettings.excludedFolders.join(', '),
                  ),
                  trailing: const Icon(Icons.add),
                  onTap: () => _manageExcludedFolders(context, ref, appSettings),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Cloud & sync (optional)',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.cloud_off_outlined),
                  title: const Text('Offline mode'),
                  subtitle: const Text(
                    'Run scanning, compression, and storage 100% locally.',
                  ),
                  value: syncState.offlineMode,
                  onChanged: (bool value) {
                    ref
                        .read(backendSyncProvider.notifier)
                        .setOfflineMode(value);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: const Text('Backend URL'),
                  subtitle: Text(syncState.baseUrl),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () =>
                      _editBackendUrl(context, ref, syncState.baseUrl),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: const Text('Sync status'),
                  subtitle: Text(syncState.lastStatusMessage),
                  trailing: syncState.isSyncing
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : FilledButton.tonal(
                          onPressed: () =>
                              ref.read(backendSyncProvider.notifier).syncNow(),
                          child: const Text('Sync'),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'About',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text(AppConstants.appName),
              subtitle: const Text(
                '${AppConstants.applicationId} • '
                'v${AppConstants.versionName}+${AppConstants.versionCode}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showAbout(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreSamples(BuildContext context, WidgetRef ref) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await ref.read(clutterItemsProvider.notifier).resetToSamples();
    messenger.showSnackBar(
      const SnackBar(content: Text('Sample items restored.')),
    );
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final bool confirmed = await showConfirmDialog(
      context: context,
      title: 'Clear all items?',
      message:
          'This removes all clutter items stored locally on this device. '
          'This action cannot be undone.',
      confirmLabel: 'Clear all',
    );

    if (confirmed) {
      await ref.read(clutterItemsProvider.notifier).clearAll();
      messenger.showSnackBar(
        const SnackBar(content: Text('All items cleared.')),
      );
    }
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: AppConstants.appName,
      applicationVersion:
          '${AppConstants.versionName}+${AppConstants.versionCode}',
      applicationIcon: const Icon(Icons.inventory_2_outlined, size: 40),
      children: const <Widget>[
        Text(
          'ClutterX is a local-first starter app for sorting, tracking, '
          'and clearing household clutter.',
        ),
      ],
    );
  }

  String _cameraSubtitle(DeviceStatusState state) {
    if (!state.permissions.hasCamera) return 'Camera hardware unavailable';
    if (state.cameraRevoked) return 'Revoked in settings • Tap to re-enable';
    return switch (state.permissions.cameraState) {
      PermissionAccessState.granted => 'Granted • Tap to manage in Settings',
      PermissionAccessState.denied => 'Denied • Tap to allow camera access',
      PermissionAccessState.permanentlyDeniedOrUnrequested =>
        'Not granted • Tap to request or open Settings',
      PermissionAccessState.unavailable => 'Camera hardware unavailable',
      PermissionAccessState.selectedOnly => 'Granted',
    };
  }

  String _mediaSubtitle(DeviceStatusState state) {
    if (state.mediaRevoked) return 'Revoked in settings • Tap to re-enable';
    return switch (state.permissions.mediaState) {
      PermissionAccessState.granted => 'Full photo & video access',
      PermissionAccessState.selectedOnly =>
        'Selected photos/videos only (Android 14+) • Tap to update',
      PermissionAccessState.denied => 'Denied • Tap to allow media access',
      PermissionAccessState.permanentlyDeniedOrUnrequested =>
        'Not granted • Tap to request or open Settings',
      PermissionAccessState.unavailable => 'Media access unavailable',
    };
  }

  String _deviceHealthSubtitle(DeviceStatusState state) {
    final DeviceConditions c = state.conditions;
    final DeviceAdaptation a = state.adaptation;
    final double freeGb = c.availableStorageBytes / (1024 * 1024 * 1024);
    final String batteryText = c.batteryLevel >= 0
        ? '${c.batteryLevel}%${c.isCharging ? ' (charging)' : ''}'
        : 'N/A';
    final List<String> modes = <String>[
      if (a.reduceAnimations) 'reduced animations',
      if (a.limitHeavyMedia) 'low-storage/memory media guard',
    ];
    final String adaptationText = modes.isEmpty
        ? 'Normal mode'
        : 'Adapted: ${modes.join(', ')}';
    return 'Free storage: ${freeGb.toStringAsFixed(1)} GB • '
        'Battery: $batteryText • $adaptationText';
  }

  Future<void> _handleCameraTap(
    BuildContext context,
    WidgetRef ref,
    DeviceStatusState state,
  ) async {
    if (!state.permissions.hasCamera) return;
    if (state.permissions.isCameraGranted) {
      await ref.read(deviceStatusProvider.notifier).openAppSettings();
      return;
    }
    final DevicePermissionsStatus updated = await ref
        .read(deviceStatusProvider.notifier)
        .requestCamera();
    if (!updated.isCameraGranted &&
        updated.cameraState ==
            PermissionAccessState.permanentlyDeniedOrUnrequested &&
        context.mounted) {
      await ref.read(deviceStatusProvider.notifier).openAppSettings();
    }
  }

  Future<void> _handleMediaTap(
    BuildContext context,
    WidgetRef ref,
    DeviceStatusState state,
  ) async {
    if (state.permissions.mediaState == PermissionAccessState.granted) {
      await ref.read(deviceStatusProvider.notifier).openAppSettings();
      return;
    }
    final DevicePermissionsStatus updated = await ref
        .read(deviceStatusProvider.notifier)
        .requestMedia();
    if (!updated.hasAnyMediaAccess &&
        updated.mediaState ==
            PermissionAccessState.permanentlyDeniedOrUnrequested &&
        context.mounted) {
      await ref.read(deviceStatusProvider.notifier).openAppSettings();
    }
  }

  Future<void> _editBackendUrl(
    BuildContext context,
    WidgetRef ref,
    String currentUrl,
  ) async {
    final TextEditingController controller = TextEditingController(
      text: currentUrl,
    );
    final String? updated = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Backend API URL'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'https://api.clutterx.app',
              border: OutlineInputBorder(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (updated != null && updated.isNotEmpty) {
      await ref.read(backendSyncProvider.notifier).setBaseUrl(updated);
    }
  }

  Future<void> _manageExcludedFolders(
    BuildContext context,
    WidgetRef ref,
    AppSettings current,
  ) async {
    final TextEditingController folderCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Exclude folder'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: folderCtrl,
                decoration: const InputDecoration(
                  hintText: 'e.g. Screenshots or WhatsApp Images',
                  border: OutlineInputBorder(),
                ),
              ),
              if (current.excludedFolders.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: current.excludedFolders
                      .map(
                        (String folder) => InputChip(
                          label: Text(folder),
                          onDeleted: () {
                            ref
                                .read(appSettingsProvider.notifier)
                                .removeExcludedFolder(folder);
                            Navigator.of(dialogContext).pop();
                          },
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                ref
                    .read(appSettingsProvider.notifier)
                    .addExcludedFolder(folderCtrl.text);
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    folderCtrl.dispose();
  }
}
