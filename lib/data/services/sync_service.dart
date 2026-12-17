import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../remote/users_api.dart';

class SyncService {
  SyncService({
    required this.db,
    required this.api,
    Future<List<ConnectivityResult>> Function()? connectivityCheck,
  }) : _connectivityCheck =
            connectivityCheck ?? Connectivity().checkConnectivity;

  final AppDatabase db;
  final UsersApi api;
  final Future<List<ConnectivityResult>> Function() _connectivityCheck;
  bool _isRunning = false;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  final _status = StreamController<SyncStatus>.broadcast();

  Stream<SyncStatus> get statusStream => _status.stream;

  void start() {
    _subscription ??= Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        syncNow();
      }
    });
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _status.close();
  }

  Future<void> syncNow() async {
    if (_isRunning) return;
    _isRunning = true;
    var pendingCount = 0;
    var failedCount = 0;
    try {
      final connectivity = await _connectivityCheck();
      if (connectivity.every((result) => result == ConnectivityResult.none)) {
        _status.add(const SyncStatus(pending: 0, failed: 0, isSyncing: false));
        return;
      }

      final now = DateTime.now();
      final rows = await db.customSelect('''
SELECT * FROM sync_queue
WHERE status IN ('pending', 'failed')
ORDER BY created_at
''').get();
      pendingCount = rows.length;

      for (final row in rows) {
        final nextRetry = row.read<int?>('next_retry_at');
        if (nextRetry != null &&
            DateTime.fromMillisecondsSinceEpoch(nextRetry).isAfter(now)) {
          continue;
        }
        try {
          await db.transaction(() async {
            final payload =
                jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
            switch (row.read<String>('operation')) {
              case 'CREATE':
                final response = await api.createUser(payload);
                final remoteId = response['id'] is int
                    ? response['id'] as int
                    : int.tryParse(response['id']?.toString() ?? '');
                if (remoteId == null) {
                  throw Exception('Server did not return a remote id');
                }
                await db.customUpdate(
                  '''
UPDATE contacts SET remote_id = ?, sync_status = 'synced', updated_at = ?
WHERE local_id = ?
''',
                  variables: [
                    Variable.withInt(remoteId),
                    Variable.withInt(DateTime.now().millisecondsSinceEpoch),
                    Variable.withString(row.read<String>('contact_id')),
                  ],
                );
                break;
              case 'UPDATE':
                final contact = await db.customSelect(
                  'SELECT remote_id FROM contacts WHERE local_id = ? LIMIT 1',
                  variables: [
                    Variable.withString(row.read<String>('contact_id'))
                  ],
                ).getSingleOrNull();
                final remoteId = contact?.read<int?>('remote_id');
                if (remoteId == null) {
                  throw Exception('Cannot update a contact without a remote id');
                }
                await api.updateUser(remoteId, payload);
                await db.customUpdate(
                  '''
UPDATE contacts SET sync_status = 'synced', updated_at = ?
WHERE local_id = ?
''',
                  variables: [
                    Variable.withInt(DateTime.now().millisecondsSinceEpoch),
                    Variable.withString(row.read<String>('contact_id')),
                  ],
                );
                break;
              case 'DELETE':
                final remoteId = payload['id'] is int
                    ? payload['id'] as int
                    : int.tryParse(payload['id']?.toString() ?? '');
                if (remoteId == null) {
                  throw Exception('Missing remote id for delete');
                }
                await api.deleteUser(remoteId);
                await db.customUpdate(
                  'DELETE FROM contacts WHERE local_id = ?',
                  variables: [
                    Variable.withString(row.read<String>('contact_id'))
                  ],
                );
                break;
            }
            await db.customUpdate(
              'DELETE FROM sync_queue WHERE id = ?',
              variables: [Variable.withString(row.read<String>('id'))],
            );
          });
        } catch (error) {
          final retryCount = row.read<int>('retry_count') + 1;
          final delaySeconds = (1 << retryCount).clamp(2, 300);
          await db.customUpdate(
            '''
UPDATE sync_queue SET status = 'failed', retry_count = ?, last_error = ?, next_retry_at = ?
WHERE id = ?
''',
            variables: [
              Variable.withInt(retryCount),
              Variable.withString(error.toString()),
              Variable.withInt(DateTime.now()
                  .add(Duration(seconds: delaySeconds))
                  .millisecondsSinceEpoch),
              Variable.withString(row.read<String>('id')),
            ],
          );
          await db.customUpdate(
            "UPDATE contacts SET sync_status = 'failed' WHERE local_id = ?",
            variables: [
              Variable.withString(row.read<String>('contact_id'))
            ],
          );
          failedCount++;
        }
      }

      final remaining = await db
          .customSelect('SELECT status FROM sync_queue')
          .get();
      pendingCount =
          remaining.where((row) => row.read<String>('status') == 'pending').length;
      failedCount =
          remaining.where((row) => row.read<String>('status') == 'failed').length;
    } finally {
      _isRunning = false;
      _status.add(SyncStatus(
        pending: pendingCount,
        failed: failedCount,
        isSyncing: false,
      ));
    }
  }

  Future<SyncStatus> getStatus() async {
    final rows =
        await db.customSelect('SELECT status FROM sync_queue').get();
    return SyncStatus(
      pending: rows
          .where((row) => row.read<String>('status') == 'pending')
          .length,
      failed: rows
          .where((row) => row.read<String>('status') == 'failed')
          .length,
      isSyncing: _isRunning,
    );
  }

  Future<void> retryFailed() async {
    await db.customUpdate(
      "UPDATE sync_queue SET status = 'pending', next_retry_at = NULL WHERE status = 'failed'",
    );
    await syncNow();
  }
}

class SyncStatus {
  const SyncStatus({
    required this.pending,
    required this.failed,
    required this.isSyncing,
  });

  final int pending;
  final int failed;
  final bool isSyncing;
}
