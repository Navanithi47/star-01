import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/processing_record.dart';
import '../../providers/processing_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';

/// Displays real local processing history and space saved.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<ProcessingRecord> records = ref.watch(processingHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: <Widget>[
          if (records.isNotEmpty)
            IconButton(
              tooltip: 'Clear history',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final bool confirmed = await showConfirmDialog(
                  context: context,
                  title: 'Clear processing history?',
                  message:
                      'Remove all recorded processing history from this device?',
                  confirmLabel: 'Clear',
                );
                if (confirmed) {
                  await ref
                      .read(processingHistoryProvider.notifier)
                      .clearHistory();
                }
              },
            ),
        ],
      ),
      body: records.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: const <Widget>[
                EmptyState(
                  icon: Icons.history,
                  title: 'No processing history yet',
                  message:
                      'Completed compression and gallery optimization runs '
                      'will be logged here with actual byte savings.',
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: records.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final ProcessingRecord record = records[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(record.title),
                    subtitle: Text(
                      '${record.operationType} • Saved '
                      '${AppFormatters.bytes(record.savedBytes)} • '
                      '${AppFormatters.date(record.createdAt)}',
                    ),
                  ),
                );
              },
            ),
    );
  }
}
