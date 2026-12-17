import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';

class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final db = ref.watch(appDatabaseProvider);
    final operations = db.customSelect(
      'SELECT * FROM sync_queue ORDER BY created_at',
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Synchronization')),
      body: status.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Unable to read sync status')),
        data: (value) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value.isSyncing ? 'Synchronizing...' : 'Synchronization idle',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text('Pending operations: ${value.pending}'),
                    Text('Failed operations: ${value.failed}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            StreamBuilder(
              stream: operations.watch(),
              builder: (context, snapshot) {
                final rows = snapshot.data;
                if (rows == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (rows.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.cloud_done),
                      title: Text('Queue is empty'),
                      subtitle: Text('All local changes are synchronized'),
                    ),
                  );
                }
                return Column(
                  children: rows
                      .map((row) => Card(
                            child: ListTile(
                              leading: Icon(
                                row.read<String>('status') == 'failed'
                                    ? Icons.error_outline
                                    : Icons.pending_outlined,
                              ),
                              title: Text(row.read<String>('operation')),
                              subtitle: Text(
                                row.read<String>('status') == 'failed'
                                    ? 'Failed: ${row.read<String?>('last_error') ?? 'Unknown error'}'
                                    : 'Pending - retry ${row.read<int>('retry_count')}',
                              ),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => ref.read(syncServiceProvider).syncNow(),
              icon: const Icon(Icons.sync),
              label: const Text('Retry synchronization'),
            ),
          ],
        ),
      ),
    );
  }
}
