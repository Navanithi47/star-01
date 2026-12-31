import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/processing_record.dart';
import '../../providers/processing_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';

/// Displays recoverable items from previous optimization operations.
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<ProcessingRecord> recoverable = ref.watch(
      recoverableRecordsProvider,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Recovery')),
      body: recoverable.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: const <Widget>[
                EmptyState(
                  icon: Icons.restore_from_trash_outlined,
                  title: 'No recoverable items',
                  message:
                      'Originals staged for safe recovery after compression or '
                      'optimization will appear here.',
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: recoverable.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final ProcessingRecord record = recoverable[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.restore),
                    title: Text(record.title),
                    subtitle: Text(
                      '${record.operationType} • '
                      '${AppFormatters.bytes(record.originalBytes)}',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () {
                        ref
                            .read(processingHistoryProvider.notifier)
                            .markRecovered(record.id);
                      },
                      child: const Text('Restore'),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
