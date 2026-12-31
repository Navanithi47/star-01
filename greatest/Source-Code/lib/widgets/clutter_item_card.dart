import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/clutter_item.dart';
import '../providers/clutter_providers.dart';
import '../utils/formatters.dart';
import 'confirm_dialog.dart';

/// Displays one clutter item and provides quick resolve, edit, and delete actions.
class ClutterItemCard extends ConsumerWidget {
  const ClutterItemCard({super.key, required this.item});

  final ClutterItem item;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete item?',
      message:
          'Remove “${item.title}” from ClutterX? This action cannot be undone.',
      confirmLabel: 'Delete',
    );

    if (confirmed) {
      await ref.read(clutterItemsProvider.notifier).removeItem(item.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool hasNote = item.note != null && item.note!.trim().isNotEmpty;

    return Card(
      child: ListTile(
        onTap: () => context.push('/edit-item/${item.id}'),
        leading: Checkbox(
          value: item.isResolved,
          onChanged: (_) {
            ref.read(clutterItemsProvider.notifier).toggleResolved(item.id);
          },
        ),
        title: Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(
            decoration: item.isResolved ? TextDecoration.lineThrough : null,
            color: item.isResolved ? colorScheme.outline : null,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 4),
            Text(
              '${item.category} • ${item.location}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (hasNote) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                item.note!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              AppFormatters.date(item.createdAt),
              style: textTheme.labelSmall?.copyWith(color: colorScheme.outline),
            ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Delete ${item.title}',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _confirmDelete(context, ref),
        ),
        isThreeLine: hasNote,
      ),
    );
  }
}
