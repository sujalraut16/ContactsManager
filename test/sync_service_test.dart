import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:contacts_manager/data/database/app_database.dart';
import 'package:contacts_manager/data/remote/users_api.dart';
import 'package:contacts_manager/data/services/sync_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockUsersApi extends Mock implements UsersApi {}

void main() {
  late AppDatabase db;
  late MockUsersApi api;
  late SyncService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = MockUsersApi();
    service = SyncService(
      db: db,
      api: api,
      connectivityCheck: () async => [ConnectivityResult.wifi],
    );
  });

  tearDown(() async {
    await service.dispose();
    await db.close();
  });

  Future<void> insertPendingCreate() async {
    await db.customInsert(
      '''
INSERT INTO contacts
(local_id, remote_id, first_name, last_name, email, phone, sync_status, is_deleted, created_at, updated_at)
VALUES ('local-1', NULL, 'Ada', 'Lovelace', 'ada@example.com', '123456789', 'pending', 0, 1, 1)
''',
    );
    await db.customInsert(
      '''
INSERT INTO sync_queue
(id, contact_id, operation, payload, status, retry_count, created_at)
VALUES ('queue-1', 'local-1', 'CREATE', '{"firstName":"Ada"}', 'pending', 0, 1)
''',
    );
  }

  test('successful synchronization marks contact synced and clears queue',
      () async {
    await insertPendingCreate();
    when(() => api.createUser(any())).thenAnswer(
      (_) async => {'id': 99},
    );

    await service.syncNow();

    final contact = await db
        .customSelect('SELECT remote_id, sync_status FROM contacts')
        .getSingle();
    final queue =
        await db.customSelect('SELECT * FROM sync_queue').get();
    expect(contact.read<int?>('remote_id'), 99);
    expect(contact.read<String>('sync_status'), 'synced');
    expect(queue, isEmpty);
  });

  test('failed synchronization retains queue and increments retry count',
      () async {
    await insertPendingCreate();
    when(() => api.createUser(any())).thenThrow(Exception('offline'));

    await service.syncNow();

    final queue = await db
        .customSelect('SELECT status, retry_count FROM sync_queue')
        .getSingle();
    expect(queue.read<String>('status'), 'failed');
    expect(queue.read<int>('retry_count'), 1);
  });
}
