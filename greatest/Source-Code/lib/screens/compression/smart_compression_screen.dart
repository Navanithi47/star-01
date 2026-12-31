import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/app_settings.dart';
import '../../models/device_status.dart';
import '../../models/processing_record.dart';
import '../../models/sqlite_models.dart';
import '../../providers/app_settings_provider.dart';
import '../../providers/batch_optimization_provider.dart';
import '../../providers/device_provider.dart';
import '../../providers/processing_provider.dart';
import '../../providers/storage_breakdown_provider.dart';
import '../../services/clutter_database_service.dart';
import '../../services/storage_calculator.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stat_card.dart';

final compressionQueueSummaryProvider =
    FutureProvider<({List<QueueJob> pendingJobs, Map<String, int> workStatus})>(
      (ref) async {
        ref.watch(processingHistoryProvider);
        ref.watch(batchOptimizationProvider);
        final ClutterDatabaseService? db = ref.watch(clutterDatabaseProvider);
        final List<QueueJob> pendingJobs = db != null
            ? await db.getPendingQueueJobs()
            : const <QueueJob>[];
        final Map<String, int> workStatus = await ref
            .read(devicePlatformServiceProvider)
            .getBackgroundWorkStatus();
        return (pendingJobs: pendingJobs, workStatus: workStatus);
      },
    );

/// Smart Compression workspace showing real device capacity, SQLite queue,
/// WorkManager background status, and synchronized savings.
class SmartCompressionScreen extends ConsumerWidget {
  const SmartCompressionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final ProcessingStats stats = ref.watch(processingStatsProvider);
    final StorageBreakdown breakdown = ref.watch(storageBreakdownProvider);
    final AppSettings settings = ref.watch(appSettingsProvider);
    final BatchOptimizationState batchState = ref.watch(
      batchOptimizationProvider,
    );
    final queueAsync = ref.watch(compressionQueueSummaryProvider);
    final DeviceConditions conditions = deviceStatus.conditions;
    final DeviceAdaptation adaptation = deviceStatus.adaptation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Compression'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh queue',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(compressionQueueSummaryProvider),
          ),
        ],
      ),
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
                  label: 'Potential save',
                  value: AppFormatters.bytes(breakdown.potentialSavingsBytes),
                  icon: Icons.auto_awesome_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  label: 'Optimized',
                  value: AppFormatters.bytes(breakdown.optimizedCopyBytes),
                  icon: Icons.compress,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Quality',
                  value: '${settings.compressionQuality}%',
                  icon: Icons.tune,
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
          queueAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (summary) {
              final int bgQueued = summary.workStatus['queued'] ?? 0;
              final int bgRunning = summary.workStatus['running'] ?? 0;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.queue_outlined),
                  title: const Text('Compression queue'),
                  subtitle: Text(
                    'SQLite pending: ${summary.pendingJobs.length} • '
                    'Background WorkManager: $bgRunning running, $bgQueued queued'
                    '${batchState.isActive ? ' • Batch ${batchState.processedCount}/${batchState.totalCount}' : ''}',
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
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
                'Protect Originals is ${settings.protectOriginals ? 'ON' : 'OFF'}. '
                'Select photos from Gallery Optimizer or capture media with Camera.',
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
