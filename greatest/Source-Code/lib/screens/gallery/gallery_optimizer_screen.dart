import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../models/device_status.dart';
import '../../models/gallery_media_item.dart';
import '../../models/processing_record.dart';
import '../../providers/batch_optimization_provider.dart';
import '../../providers/device_provider.dart';
import '../../providers/gallery_scanner_provider.dart';
import '../../providers/processing_provider.dart';
import '../../services/adaptive_compression_engine.dart';
import '../../services/large_old_media_detector.dart';
import '../../services/screenshot_detector.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stat_card.dart';

enum _GalleryTab { allMedia, screenshots, largeOld }

/// Gallery Optimizer screen powered by paginated Android MediaStore scanning.
class GalleryOptimizerScreen extends ConsumerStatefulWidget {
  const GalleryOptimizerScreen({super.key});

  @override
  ConsumerState<GalleryOptimizerScreen> createState() =>
      _GalleryOptimizerScreenState();
}

class _GalleryOptimizerScreenState
    extends ConsumerState<GalleryOptimizerScreen> {
  _GalleryTab _tab = _GalleryTab.allMedia;

  @override
  Widget build(BuildContext context) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final DevicePermissionsStatus permissions = deviceStatus.permissions;
    final DeviceConditions conditions = deviceStatus.conditions;
    final GalleryScannerState scanState = ref.watch(galleryScannerProvider);
    final List<ScreenshotMatch> screenshots = ref.watch(
      detectedScreenshotsProvider,
    );
    final Set<String> selectedUris = ref.watch(selectedScreenshotUrisProvider);
    final List<LargeOldMediaMatch> largeOldMatches = ref.watch(
      largeOldMediaMatchesProvider,
    );
    final Set<String> selectedLargeOldUris = ref.watch(
      selectedLargeOldUrisProvider,
    );
    final LargeOldMediaThresholds thresholds = ref.watch(
      largeOldThresholdsProvider,
    );
    final Set<String> selectedPhotoUris = ref.watch(
      selectedGalleryPhotoUrisProvider,
    );
    final BatchOptimizationState batchState = ref.watch(
      batchOptimizationProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gallery Optimizer'),
        actions: <Widget>[
          if (permissions.hasAnyMediaAccess)
            IconButton(
              tooltip: 'Scan gallery',
              icon: const Icon(Icons.refresh),
              onPressed: scanState.isLoading
                  ? null
                  : () => ref
                        .read(galleryScannerProvider.notifier)
                        .scanFirstPage(),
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
                  if (updated.hasAnyMediaAccess) {
                    await ref
                        .read(galleryScannerProvider.notifier)
                        .scanFirstPage();
                  } else if (updated.mediaState ==
                      PermissionAccessState.permanentlyDeniedOrUnrequested) {
                    await ref
                        .read(deviceStatusProvider.notifier)
                        .openAppSettings();
                  }
                },
                icon: const Icon(Icons.perm_media_outlined),
                label: const Text('Grant Media Access'),
              ),
            )
          else if (!scanState.hasScannedOnce && !scanState.isLoading)
            EmptyState(
              icon: Icons.auto_awesome_outlined,
              title: permissions.isSelectedMediaOnly
                  ? 'Selected media ready'
                  : 'Gallery access active',
              message: permissions.isSelectedMediaOnly
                  ? 'Android 14+ selected-media mode is active. Scan your '
                        'selected items or add more media.'
                  : 'Scan your device MediaStore to inspect photos, videos, '
                        'dimensions, formats, and file sizes.',
              action: FilledButton.icon(
                onPressed: () =>
                    ref.read(galleryScannerProvider.notifier).scanFirstPage(),
                icon: const Icon(Icons.search),
                label: const Text('Scan gallery'),
              ),
            )
          else if (scanState.isLoading && scanState.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (scanState.items.isEmpty)
            EmptyState(
              icon: Icons.photo_library_outlined,
              title: 'No accessible media found',
              message: permissions.isSelectedMediaOnly
                  ? 'No photos or videos are currently selected.'
                  : 'No photos or videos were returned by MediaStore.',
              action: FilledButton.icon(
                onPressed: () =>
                    ref.read(deviceStatusProvider.notifier).requestMedia(),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Select media'),
              ),
            )
          else ...<Widget>[
            SegmentedButton<_GalleryTab>(
              segments: <ButtonSegment<_GalleryTab>>[
                ButtonSegment<_GalleryTab>(
                  value: _GalleryTab.allMedia,
                  label: Text('All (${scanState.items.length})'),
                ),
                ButtonSegment<_GalleryTab>(
                  value: _GalleryTab.screenshots,
                  label: Text('Screenshots (${screenshots.length})'),
                ),
                ButtonSegment<_GalleryTab>(
                  value: _GalleryTab.largeOld,
                  label: Text('Large/Old (${largeOldMatches.length})'),
                ),
              ],
              selected: <_GalleryTab>{_tab},
              showSelectedIcon: false,
              onSelectionChanged: (Set<_GalleryTab> selection) {
                setState(() => _tab = selection.first);
              },
            ),
            const SizedBox(height: 12),
            if (_tab == _GalleryTab.screenshots) ...<Widget>[
              if (screenshots.isEmpty)
                const EmptyState(
                  icon: Icons.screenshot_outlined,
                  title: 'No screenshots detected',
                  message:
                      'Detected screenshots from your Screenshots folder or '
                      'screen-resolution PNGs will appear here for manual review.',
                )
              else ...<Widget>[
                Row(
                  children: <Widget>[
                    Text('${selectedUris.length} selected'),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        if (selectedUris.length == screenshots.length) {
                          ref
                              .read(selectedScreenshotUrisProvider.notifier)
                              .clear();
                        } else {
                          ref
                              .read(selectedScreenshotUrisProvider.notifier)
                              .selectAll(
                                screenshots.map((m) => m.item.uri),
                              );
                        }
                      },
                      child: Text(
                        selectedUris.length == screenshots.length
                            ? 'Clear'
                            : 'Select all',
                      ),
                    ),
                  ],
                ),
                for (final ScreenshotMatch match in screenshots) ...<Widget>[
                  _GalleryMediaCard(
                    item: match.item,
                    subtitleExtra: match.reasons.join(' • '),
                    isSelected: selectedUris.contains(match.item.uri),
                    onToggleSelect: () => ref
                        .read(selectedScreenshotUrisProvider.notifier)
                        .toggle(match.item.uri),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ] else if (_tab == _GalleryTab.largeOld) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${selectedLargeOldUris.length} selected • '
                      '>=${thresholds.largePhotoBytes ~/ (1024 * 1024)}MB photo, '
                      '>=${thresholds.largeVideoBytes ~/ (1024 * 1024)}MB video, '
                      '>=${thresholds.olderThanDays}d',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Configure thresholds',
                    icon: const Icon(Icons.tune),
                    onPressed: () =>
                        _configureThresholds(context, ref, thresholds),
                  ),
                  if (largeOldMatches.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        if (selectedLargeOldUris.length ==
                            largeOldMatches.length) {
                          ref
                              .read(selectedLargeOldUrisProvider.notifier)
                              .clear();
                        } else {
                          ref
                              .read(selectedLargeOldUrisProvider.notifier)
                              .selectAll(
                                largeOldMatches.map((m) => m.item.uri),
                              );
                        }
                      },
                      child: Text(
                        selectedLargeOldUris.length == largeOldMatches.length
                            ? 'Clear'
                            : 'Select all',
                      ),
                    ),
                ],
              ),
              if (largeOldMatches.isEmpty)
                const EmptyState(
                  icon: Icons.manage_search_outlined,
                  title: 'No large or old media matched',
                  message:
                      'Adjust your size or age thresholds with the tune icon '
                      'to review older or larger photos and videos.',
                )
              else
                for (final LargeOldMediaMatch match
                    in largeOldMatches) ...<Widget>[
                  _GalleryMediaCard(
                    item: match.item,
                    subtitleExtra: match.reasons.join(' • '),
                    isSelected: selectedLargeOldUris.contains(match.item.uri),
                    onToggleSelect: () => ref
                        .read(selectedLargeOldUrisProvider.notifier)
                        .toggle(match.item.uri),
                  ),
                  const SizedBox(height: 8),
                ],
            ] else ...<Widget>[
              if (batchState.status != BatchJobStatus.idle)
                _BatchProgressCard(batchState: batchState),
              Row(
                children: <Widget>[
                  Text('${selectedPhotoUris.length} selected'),
                  const Spacer(),
                  if (selectedPhotoUris.isNotEmpty && !batchState.isActive)
                    FilledButton.tonalIcon(
                      onPressed: () {
                        final List<GalleryMediaItem> selectedItems = scanState
                            .items
                            .where(
                              (GalleryMediaItem i) =>
                                  selectedPhotoUris.contains(i.uri),
                            )
                            .toList(growable: false);
                        ref
                            .read(batchOptimizationProvider.notifier)
                            .startBatch(selectedItems);
                      },
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Optimize'),
                    ),
                  TextButton(
                    onPressed: () {
                      final Iterable<String> photoUris = scanState.items
                          .where((GalleryMediaItem i) => !i.isVideo)
                          .map((GalleryMediaItem i) => i.uri);
                      if (selectedPhotoUris.isNotEmpty) {
                        ref
                            .read(selectedGalleryPhotoUrisProvider.notifier)
                            .clear();
                      } else {
                        ref
                            .read(selectedGalleryPhotoUrisProvider.notifier)
                            .selectAll(photoUris);
                      }
                    },
                    child: Text(
                      selectedPhotoUris.isNotEmpty ? 'Clear' : 'Select photos',
                    ),
                  ),
                ],
              ),
              for (final GalleryMediaItem item in scanState.items) ...<Widget>[
                _GalleryMediaCard(
                  item: item,
                  subtitleExtra:
                      batchState.optimizedUris.contains(item.uri)
                          ? 'Optimized copy saved'
                          : null,
                  isSelected: item.isVideo
                      ? null
                      : selectedPhotoUris.contains(item.uri),
                  onToggleSelect: item.isVideo
                      ? null
                      : () => ref
                            .read(selectedGalleryPhotoUrisProvider.notifier)
                            .toggle(item.uri),
                ),
                const SizedBox(height: 8),
              ],
            ],
            if (scanState.hasMore)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  onPressed: scanState.isLoading
                      ? null
                      : () => ref
                            .read(galleryScannerProvider.notifier)
                            .loadNextPage(),
                  icon: scanState.isLoading
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(
                    scanState.isLoading ? 'Loading...' : 'Load more media',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _configureThresholds(
    BuildContext context,
    WidgetRef ref,
    LargeOldMediaThresholds current,
  ) async {
    final TextEditingController photoCtrl = TextEditingController(
      text: '${current.largePhotoBytes ~/ (1024 * 1024)}',
    );
    final TextEditingController videoCtrl = TextEditingController(
      text: '${current.largeVideoBytes ~/ (1024 * 1024)}',
    );
    final TextEditingController daysCtrl = TextEditingController(
      text: '${current.olderThanDays}',
    );

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Large & old thresholds'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: photoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Large photo (MB)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: videoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Large video (MB)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: daysCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Older than (days)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Apply'),
            ),
          ],
        );
      },
    );

    if (saved == true) {
      ref.read(largeOldThresholdsProvider.notifier).update(
            largePhotoMb: int.tryParse(photoCtrl.text.trim()),
            largeVideoMb: int.tryParse(videoCtrl.text.trim()),
            olderThanDays: int.tryParse(daysCtrl.text.trim()),
          );
    }

    photoCtrl.dispose();
    videoCtrl.dispose();
    daysCtrl.dispose();
  }
}

class _BatchProgressCard extends ConsumerWidget {
  const _BatchProgressCard({required this.batchState});

  final BatchOptimizationState batchState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String statusText = switch (batchState.status) {
      BatchJobStatus.running =>
        'Optimizing ${batchState.currentItemName ?? '...'} '
            '(${batchState.processedCount}/${batchState.totalCount})',
      BatchJobStatus.paused =>
        'Paused (${batchState.processedCount}/${batchState.totalCount})',
      BatchJobStatus.completed =>
        'Completed: ${batchState.optimizedCount} optimized, '
            '${batchState.skippedCount} skipped, '
            'saved ${AppFormatters.bytes(batchState.totalSavedBytes)}',
      BatchJobStatus.cancelled =>
        'Cancelled after ${batchState.processedCount}/${batchState.totalCount}',
      BatchJobStatus.idle => '',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(statusText, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: batchState.progress),
            if (batchState.isActive) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  TextButton(
                    onPressed: () {
                      final notifier = ref.read(
                        batchOptimizationProvider.notifier,
                      );
                      if (batchState.status == BatchJobStatus.paused) {
                        notifier.resume();
                      } else {
                        notifier.pause();
                      }
                    },
                    child: Text(
                      batchState.status == BatchJobStatus.paused
                          ? 'Resume'
                          : 'Pause',
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(batchOptimizationProvider.notifier).cancel(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GalleryMediaCard extends ConsumerWidget {
  const _GalleryMediaCard({
    required this.item,
    this.subtitleExtra,
    this.isSelected,
    this.onToggleSelect,
  });

  final GalleryMediaItem item;
  final String? subtitleExtra;
  final bool? isSelected;
  final VoidCallback? onToggleSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Uint8List?> thumbAsync = ref.watch(
      galleryThumbnailProvider(item),
    );
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: ListTile(
        onTap: onToggleSelect,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isSelected != null)
              Checkbox(
                value: isSelected,
                onChanged: (_) => onToggleSelect?.call(),
              ),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 52,
                height: 52,
                child: thumbAsync.when(
                  data: (Uint8List? bytes) {
                    if (bytes == null || bytes.isEmpty) {
                      return Container(
                        color: colorScheme.secondaryContainer,
                        child: Icon(
                          item.isVideo
                              ? Icons.videocam_outlined
                              : Icons.image_outlined,
                        ),
                      );
                    }
                    return Image.memory(bytes, fit: BoxFit.cover);
                  },
                  loading: () => Container(
                    color: colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.image_outlined, size: 20),
                  ),
                  error: (_, _) => Container(
                    color: colorScheme.secondaryContainer,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
            ),
          ],
        ),
        title: Text(
          item.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${item.formatLabel} • ${item.resolutionLabel} • '
          '${AppFormatters.bytes(item.sizeBytes)} • #${item.mediaId}'
          '${subtitleExtra != null ? '\n$subtitleExtra' : ''}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: item.isVideo
            ? null
            : IconButton(
                tooltip: 'Adaptive compress',
                icon: const Icon(Icons.compress),
                onPressed: () => _compressPhoto(context, ref, item),
              ),
      ),
    );
  }

  Future<void> _compressPhoto(
    BuildContext context,
    WidgetRef ref,
    GalleryMediaItem item,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool limitHeavyMedia = ref
        .read(deviceStatusProvider)
        .adaptation
        .limitHeavyMedia;
    final CompressionPlan plan = AdaptiveCompressionEngine.plan(
      item: item,
      limitHeavyMedia: limitHeavyMedia,
    );

    final AdaptiveCompressionResult result = await ref
        .read(devicePlatformServiceProvider)
        .compressImageAdaptive(item: item, plan: plan);

    if (!result.skipped && result.savedBytes > 0) {
      await ref.read(processingHistoryProvider.notifier).addRecord(
            ProcessingRecord(
              id: const Uuid().v4(),
              title: item.displayName,
              operationType: 'Adaptive Compression (${result.outputFormat})',
              originalBytes: result.originalBytes,
              processedBytes: result.compressedBytes,
              isRecoverable: true,
              createdAt: DateTime.now(),
            ),
          );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Saved ${AppFormatters.bytes(result.savedBytes)} '
            '(${result.outputFormat})',
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(result.reason ?? plan.reason),
        ),
      );
    }
  }
}
