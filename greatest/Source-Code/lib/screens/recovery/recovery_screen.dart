import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/gallery_media_item.dart';
import '../../providers/device_provider.dart';
import '../../providers/gallery_scanner_provider.dart';
import '../../providers/processing_provider.dart';
import '../../providers/recovery_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

/// Displays ClutterX-managed recovery items with real file references,
/// thumbnails, restore verification, and deletion/recovery history.
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<RecoveryEntry>> entriesAsync = ref.watch(
      managedRecoveryEntriesProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recovery'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Verify file availability',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(managedRecoveryEntriesProvider),
          ),
        ],
      ),
      body: entriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object err, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            EmptyState(
              icon: Icons.error_outline,
              title: 'Unable to load recovery state',
              message: '$err',
            ),
          ],
        ),
        data: (List<RecoveryEntry> entries) {
          final List<RecoveryEntry> available = entries
              .where((RecoveryEntry e) => e.status == RecoveryStatus.available)
              .toList(growable: false);
          final List<RecoveryEntry> history = entries
              .where((RecoveryEntry e) => e.status != RecoveryStatus.available)
              .toList(growable: false);

          if (entries.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: const <Widget>[
                EmptyState(
                  icon: Icons.restore_from_trash_outlined,
                  title: 'No recoverable items',
                  message:
                      'Originals preserved during ClutterX optimization will '
                      'appear here with their real file references.',
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: <Widget>[
              SectionHeader(
                title: 'Available to restore (${available.length})',
              ),
              const SizedBox(height: 8),
              if (available.isEmpty)
                const EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'No pending recoverable originals',
                  message:
                      'Files permanently erased outside ClutterX are marked '
                      'unavailable below and are never falsely reported as recoverable.',
                )
              else
                for (final RecoveryEntry entry in available) ...<Widget>[
                  _RecoveryCard(entry: entry),
                  const SizedBox(height: 8),
                ],
              if (history.isNotEmpty) ...<Widget>[
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'Deletion & recovery history (${history.length})',
                ),
                const SizedBox(height: 8),
                for (final RecoveryEntry entry in history) ...<Widget>[
                  _RecoveryCard(entry: entry),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _RecoveryCard extends ConsumerWidget {
  const _RecoveryCard({required this.entry});

  final RecoveryEntry entry;

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String? checkTarget = entry.originalPath ?? entry.mediaUri;

    if (checkTarget == null || checkTarget.isEmpty) {
      await ref
          .read(processingHistoryProvider.notifier)
          .purgeRecoverable(entry.id);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Original file reference is no longer exposed by Android.',
          ),
        ),
      );
      return;
    }

    final bool exists = await ref
        .read(devicePlatformServiceProvider)
        .checkFileReferenceExists(checkTarget);
    if (!exists) {
      await ref
          .read(processingHistoryProvider.notifier)
          .purgeRecoverable(entry.id);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Cannot restore: file was permanently erased on Android.',
          ),
        ),
      );
      return;
    }

    await ref.read(processingHistoryProvider.notifier).markRecovered(entry.id);
    messenger.showSnackBar(
      SnackBar(content: Text('Restored ${entry.title}.')),
    );
  }

  Future<void> _removeFromRecovery(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context: context,
      title: 'Remove from recovery?',
      message:
          'Mark “${entry.title}” as finalized? This updates ClutterX recovery '
          'history without deleting any system files.',
      confirmLabel: 'Finalize',
    );
    if (confirmed) {
      await ref
          .read(processingHistoryProvider.notifier)
          .purgeRecoverable(entry.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GalleryMediaItem? thumbItem = entry.toThumbnailItem();
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final String statusLabel = switch (entry.status) {
      RecoveryStatus.available => 'Recoverable',
      RecoveryStatus.restored => 'Restored',
      RecoveryStatus.permanentlyErased => 'Unavailable (permanently erased)',
    };

    return Card(
      child: ListTile(
        leading: thumbItem != null
            ? _RecoveryThumbnail(item: thumbItem)
            : CircleAvatar(
                backgroundColor: colorScheme.secondaryContainer,
                child: Icon(
                  entry.status == RecoveryStatus.restored
                      ? Icons.check_circle_outline
                      : (entry.status == RecoveryStatus.permanentlyErased
                            ? Icons.highlight_off
                            : Icons.restore),
                ),
              ),
        title: Text(
          entry.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '$statusLabel • ${entry.operationType}\n'
          'Original: ${AppFormatters.bytes(entry.originalBytes)} • '
          '${AppFormatters.date(entry.createdAt)}'
          '${entry.originalPath != null ? '\nRef: ${entry.originalPath}' : ''}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: entry.status == RecoveryStatus.available
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  FilledButton.tonal(
                    onPressed: () => _restore(context, ref),
                    child: const Text('Restore'),
                  ),
                  IconButton(
                    tooltip: 'Finalize',
                    icon: const Icon(Icons.close),
                    onPressed: () => _removeFromRecovery(context, ref),
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

class _RecoveryThumbnail extends ConsumerWidget {
  const _RecoveryThumbnail({required this.item});

  final GalleryMediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Uint8List?> thumbAsync = ref.watch(
      galleryThumbnailProvider(item),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 48,
        height: 48,
        child: thumbAsync.when(
          data: (Uint8List? bytes) => (bytes != null && bytes.isNotEmpty)
              ? Image.memory(bytes, fit: BoxFit.cover)
              : const Icon(Icons.image_outlined),
          loading: () => const Icon(Icons.image_outlined),
          error: (_, _) => const Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  }
}
