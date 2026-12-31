import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/device_status.dart';
import '../../models/processing_record.dart';
import '../../providers/device_provider.dart';
import '../../providers/processing_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stat_card.dart';

/// Smart Compression workspace showing real device capacity and media rules.
class SmartCompressionScreen extends ConsumerWidget {
  const SmartCompressionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final ProcessingStats stats = ref.watch(processingStatsProvider);
    final DeviceConditions conditions = deviceStatus.conditions;
    final DeviceAdaptation adaptation = deviceStatus.adaptation;

    return Scaffold(
      appBar: AppBar(title: const Text('Smart Compression')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  label: 'Free storage',
                  value: AppFormatters.bytes(conditions.availableStorageBytes),
                  icon: Icons.sd_storage_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Space saved',
                  value: AppFormatters.bytes(stats.totalSavedBytes),
                  icon: Icons.compress,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (adaptation.limitHeavyMedia) ...<Widget>[
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: const ListTile(
                leading: Icon(Icons.warning_amber_rounded),
                title: Text('Low storage / memory guard active'),
                subtitle: Text(
                  'Batch size and preview resolution are automatically reduced '
                  'to protect device stability.',
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Card(
            child: ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Media access'),
              subtitle: Text(
                deviceStatus.permissions.hasAnyMediaAccess
                    ? (deviceStatus.permissions.isSelectedMediaOnly
                          ? 'Selected media only (Android 14+)'
                          : 'Full photo & video access granted')
                    : 'Grant photo & video access to select media for compression',
              ),
              trailing: FilledButton(
                onPressed: () {
                  if (deviceStatus.permissions.hasAnyMediaAccess) {
                    context.go('/gallery');
                  } else {
                    ref.read(deviceStatusProvider.notifier).requestMedia();
                  }
                },
                child: Text(
                  deviceStatus.permissions.hasAnyMediaAccess
                      ? 'Open Gallery'
                      : 'Allow',
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          EmptyState(
            icon: Icons.compress,
            title: stats.totalProcessed == 0
                ? 'No compression jobs yet'
                : '${stats.totalProcessed} items compressed',
            message:
                'Select photos or videos from Gallery Optimizer or capture '
                'media with Camera to reduce file size while keeping quality.',
            action: FilledButton.icon(
              onPressed: () => context.go('/gallery'),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Go to Gallery Optimizer'),
            ),
          ),
        ],
      ),
    );
  }
}
