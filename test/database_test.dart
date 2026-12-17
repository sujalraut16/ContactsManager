import 'package:contacts_manager/data/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('offline contact and sync queue persist in SQLite', () async {
    final db = AppDatabase(NativeDatabase.memory());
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
VALUES ('queue-1', 'local-1', 'CREATE', '{}', 'pending', 0, 1)
''',
    );

    final contacts =
        await db.customSelect('SELECT * FROM contacts').get();
    final queue =
        await db.customSelect('SELECT * FROM sync_queue').get();

    expect(contacts, hasLength(1));
    expect(queue, hasLength(1));
    expect(queue.single.read<String>('operation'), 'CREATE');
    await db.close();
  });
}
