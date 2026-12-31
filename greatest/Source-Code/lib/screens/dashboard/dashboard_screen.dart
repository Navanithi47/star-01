import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../models/device_status.dart';
import '../../models/processing_record.dart';
import '../../providers/device_provider.dart';
import '../../providers/processing_provider.dart';
import '../../providers/storage_breakdown_provider.dart';
import '../../services/storage_calculator.dart';
import '../../utils/formatters.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';

/// First screen shown when the app opens.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final ProcessingStats stats = ref.watch(processingStatsProvider);
    final StorageBreakdown breakdown = ref.watch(storageBreakdownProvider);
    final DeviceConditions conditions = deviceStatus.conditions;

    final int totalBytes = conditions.totalStorageBytes;
    final int freeBytes = conditions.availableStorageBytes;
    final int usedBytes = totalBytes > freeBytes ? totalBytes - freeBytes : 0;
    final double usedFraction = totalBytes > 0
        ? (usedBytes / totalBytes).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
        title: const Text(AppConstants.appName),
        actions: <Widget>[
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history),
            onPressed: () => context.go('/history'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('dashboard_add_fab'),
        heroTag: 'dashboard-add-fab',
        tooltip: 'Add a new clutter item',
        onPressed: () => context.push('/add-item'),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: <Widget>[
          _StorageOverviewCard(
            freeBytes: freeBytes,
            totalBytes: totalBytes,
            usedFraction: usedFraction,
            batteryLevel: conditions.batteryLevel,
            onOptimize: () => context.go('/gallery'),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  label: 'Photos',
                  value: AppFormatters.bytes(breakdown.photoBytes),
                  icon: Icons.photo_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Videos',
                  value: AppFormatters.bytes(breakdown.videoBytes),
                  icon: Icons.videocam_outlined,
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
                  label: 'Recovered',
                  value: AppFormatters.bytes(breakdown.actualRecoveredBytes),
                  icon: Icons.check_circle_outline,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'In recovery',
                  value: '${stats.recoverableCount}',
                  icon: Icons.restore_from_trash_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'Tools',
            actionLabel: 'History',
            onAction: () => context.go('/history'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ActionChip(
                avatar: const Icon(Icons.compress, size: 18),
                label: const Text('Smart Compression'),
                onPressed: () => context.go('/compression'),
              ),
              ActionChip(
                avatar: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Camera'),
                onPressed: () => context.go('/camera'),
              ),
              ActionChip(
                avatar: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Gallery Optimizer'),
                onPressed: () => context.go('/gallery'),
              ),
              ActionChip(
                avatar: const Icon(Icons.restore_from_trash_outlined, size: 18),
                label: const Text('Recovery'),
                onPressed: () => context.go('/recovery'),
              ),
              ActionChip(
                avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                label: const Text('Clutter Items'),
                onPressed: () => context.go('/items'),
              ),
              ActionChip(
                avatar: const Icon(Icons.category_outlined, size: 18),
                label: const Text('Categories'),
                onPressed: () => context.go('/categories'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StorageOverviewCard extends StatelessWidget {
  const _StorageOverviewCard({
    required this.freeBytes,
    required this.totalBytes,
    required this.usedFraction,
    required this.batteryLevel,
    required this.onOptimize,
  });

  final int freeBytes;
  final int totalBytes;
  final double usedFraction;
  final int batteryLevel;
  final VoidCallback onOptimize;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      color: colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${AppFormatters.bytes(freeBytes)} free',
              style: textTheme.headlineSmall?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Device storage • ${AppFormatters.bytes(totalBytes)} total'
              '${batteryLevel >= 0 ? ' • Battery $batteryLevel%' : ''}',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: usedFraction,
              backgroundColor: colorScheme.surface.withAlpha(80),
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(999),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onOptimize,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Optimize gallery'),
            ),
          ],
        ),
      ),
    );
  }
}
