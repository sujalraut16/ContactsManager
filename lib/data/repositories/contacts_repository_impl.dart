import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/contact.dart';
import '../../domain/repository.dart';
import '../database/app_database.dart';
import '../remote/users_api.dart';

class ContactsRepositoryImpl implements ContactsRepository {
  ContactsRepositoryImpl(this.db, this.api);

  final AppDatabase db;
  final UsersApi api;
  final Uuid _uuid = const Uuid();

  @override
  Stream<List<Contact>> watchContacts() => db
      .customSelect(
        'SELECT * FROM contacts WHERE is_deleted = 0 ORDER BY updated_at DESC',
      )
      .watch()
      .map((rows) => rows.map(_contactFromRow).toList());

  @override
  Future<List<Contact>> searchLocal(String query) async {
    final needle = query.trim().toLowerCase();
    final rows = needle.isEmpty
        ? await db
            .customSelect(
              'SELECT * FROM contacts WHERE is_deleted = 0 ORDER BY updated_at DESC',
            )
            .get()
        : await db.customSelect(
            '''
SELECT * FROM contacts
WHERE is_deleted = 0
  AND (lower(first_name) LIKE ? OR lower(last_name) LIKE ? OR
       lower(email) LIKE ? OR lower(first_name || ' ' || last_name) LIKE ?)
ORDER BY updated_at DESC
''',
            variables: List.generate(4, (_) => Variable.withString('%$needle%')),
          ).get();
    return rows.map(_contactFromRow).toList();
  }

  @override
  Future<void> fetchNextPage({required int limit, required int skip}) async {
    final data = await api.getUsers(limit: limit, skip: skip);
    final users = List<Map<String, dynamic>>.from(data['users'] as List);
    await db.transaction(() async {
      for (final json in users) {
        final remote = Contact.fromApi(json);
        final existing = await db.customSelect(
          'SELECT * FROM contacts WHERE remote_id = ? LIMIT 1',
          variables: [Variable.withInt(remote.remoteId!)],
        ).getSingleOrNull();
        if (existing == null) {
          await _insertContact(remote);
        } else if (existing.read<String>('sync_status') == 'synced') {
          await _updateContact(remote.copyWith(
            localId: existing.read<String>('local_id'),
          ));
        }
      }
    });
  }

  @override
  Future<void> refresh() => fetchNextPage(limit: 10, skip: 0);

  @override
  Future<void> searchApi(String query) async {
    final users = await api.searchUsers(query);
    await db.transaction(() async {
      for (final item in users) {
        final remote =
            Contact.fromApi(Map<String, dynamic>.from(item as Map));
        final existing = await db.customSelect(
          'SELECT * FROM contacts WHERE remote_id = ? LIMIT 1',
          variables: [Variable.withInt(remote.remoteId!)],
        ).getSingleOrNull();
        if (existing == null) {
          await _insertContact(remote);
        } else if (existing.read<String>('sync_status') == 'synced') {
          await _updateContact(remote.copyWith(
            localId: existing.read<String>('local_id'),
          ));
        }
      }
    });
  }

  @override
  Future<void> create(Contact contact) async {
    final now = DateTime.now();
    final value = contact.copyWith(
      localId: 'local_${_uuid.v4()}',
      syncStatus: 'pending',
      createdAt: now,
      updatedAt: now,
    );
    await db.transaction(() async {
      await _insertContact(value);
      await db.customInsert(
        '''
INSERT INTO sync_queue
(id, contact_id, operation, payload, status, retry_count, last_error, created_at, next_retry_at)
VALUES (?, ?, 'CREATE', ?, 'pending', 0, NULL, ?, NULL)
''',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withString(value.localId),
          Variable.withString(jsonEncode(value.toApiJson())),
          Variable.withInt(now.millisecondsSinceEpoch),
        ],
      );
    });
  }

  @override
  Future<void> update(Contact contact) async {
    final now = DateTime.now();
    final value = contact.copyWith(updatedAt: now, syncStatus: 'pending');
    await db.transaction(() async {
      await _updateContact(value);
      final create = await db.customSelect(
        "SELECT * FROM sync_queue WHERE contact_id = ? AND operation = 'CREATE' LIMIT 1",
        variables: [Variable.withString(value.localId)],
      ).getSingleOrNull();
      if (create != null) {
        await db.customUpdate(
          '''
UPDATE sync_queue
SET payload = ?, status = 'pending', retry_count = 0,
    last_error = NULL, next_retry_at = NULL
WHERE id = ?
''',
          variables: [
            Variable.withString(jsonEncode(value.toApiJson())),
            Variable.withString(create.read<String>('id')),
          ],
        );
      } else {
        await db.customUpdate(
          "DELETE FROM sync_queue WHERE contact_id = ? AND operation = 'UPDATE'",
          variables: [Variable.withString(value.localId)],
        );
        await db.customInsert(
          '''
INSERT INTO sync_queue
(id, contact_id, operation, payload, status, retry_count, last_error, created_at, next_retry_at)
VALUES (?, ?, 'UPDATE', ?, 'pending', 0, NULL, ?, NULL)
''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withString(value.localId),
            Variable.withString(jsonEncode(value.toApiJson())),
            Variable.withInt(now.millisecondsSinceEpoch),
          ],
        );
      }
    });
  }

  @override
  Future<void> delete(Contact contact) async {
    final now = DateTime.now();
    await db.transaction(() async {
      final create = await db.customSelect(
        "SELECT id FROM sync_queue WHERE contact_id = ? AND operation = 'CREATE' LIMIT 1",
        variables: [Variable.withString(contact.localId)],
      ).getSingleOrNull();
      if (create != null) {
        await db.customUpdate(
          'DELETE FROM sync_queue WHERE contact_id = ?',
          variables: [Variable.withString(contact.localId)],
        );
        await db.customUpdate(
          'DELETE FROM contacts WHERE local_id = ?',
          variables: [Variable.withString(contact.localId)],
        );
        return;
      }

      await db.customUpdate(
        '''
UPDATE contacts SET is_deleted = 1, sync_status = 'pending', updated_at = ?
WHERE local_id = ?
''',
        variables: [
          Variable.withInt(now.millisecondsSinceEpoch),
          Variable.withString(contact.localId),
        ],
      );
      await db.customUpdate(
        "DELETE FROM sync_queue WHERE contact_id = ?",
        variables: [Variable.withString(contact.localId)],
      );
      if (contact.remoteId != null) {
        await db.customInsert(
          '''
INSERT INTO sync_queue
(id, contact_id, operation, payload, status, retry_count, last_error, created_at, next_retry_at)
VALUES (?, ?, 'DELETE', ?, 'pending', 0, NULL, ?, NULL)
''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withString(contact.localId),
            Variable.withString(jsonEncode({'id': contact.remoteId})),
            Variable.withInt(now.millisecondsSinceEpoch),
          ],
        );
      }
    });
  }

  @override
  Future<Contact?> findByRemoteId(int remoteId) async {
    final row = await db.customSelect(
      'SELECT * FROM contacts WHERE remote_id = ? AND is_deleted = 0 LIMIT 1',
      variables: [Variable.withInt(remoteId)],
    ).getSingleOrNull();
    return row == null ? null : _contactFromRow(row);
  }

  @override
  Future<List<Map<String, dynamic>>> pendingOperations() async {
    final rows = await db
        .customSelect('SELECT * FROM sync_queue ORDER BY created_at')
        .get();
    return rows.map((row) => {
          'id': row.read<String>('id'),
          'contactId': row.read<String>('contact_id'),
          'operation': row.read<String>('operation'),
          'payload': row.read<String>('payload'),
          'status': row.read<String>('status'),
          'retryCount': row.read<int>('retry_count'),
          'lastError': row.read<String?>('last_error'),
          'createdAt': row.read<int>('created_at').toString(),
          'nextRetryAt': row.read<int?>('next_retry_at')?.toString(),
        }).toList();
  }

  Future<void> _insertContact(Contact contact) => db.customInsert(
        '''
INSERT OR REPLACE INTO contacts
(local_id, remote_id, first_name, last_name, email, phone, image_url, age, gender,
 address, city, state, country, company, sync_status, is_deleted, created_at, updated_at)
VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
''',
        variables: _contactVariables(contact),
      );

  Future<void> _updateContact(Contact contact) => db.customUpdate(
        '''
UPDATE contacts SET remote_id = ?, first_name = ?, last_name = ?, email = ?, phone = ?,
 image_url = ?, age = ?, gender = ?, address = ?, city = ?, state = ?, country = ?,
 company = ?, sync_status = ?, is_deleted = ?, updated_at = ?
WHERE local_id = ?
''',
        variables: [
          Variable<int>(contact.remoteId),
          Variable.withString(contact.firstName),
          Variable.withString(contact.lastName),
          Variable.withString(contact.email),
          Variable.withString(contact.phone),
          Variable<String>(contact.image),
          Variable<int>(contact.age),
          Variable<String>(contact.gender),
          Variable<String>(contact.address),
          Variable<String>(contact.city),
          Variable<String>(contact.state),
          Variable<String>(contact.country),
          Variable<String>(contact.company),
          Variable.withString(contact.syncStatus),
          Variable.withBool(contact.isDeleted),
          Variable.withInt(contact.updatedAt.millisecondsSinceEpoch),
          Variable.withString(contact.localId),
        ],
      );

  List<Variable<Object>> _contactVariables(Contact contact) => [
        Variable.withString(contact.localId),
        Variable<int>(contact.remoteId),
        Variable.withString(contact.firstName),
        Variable.withString(contact.lastName),
        Variable.withString(contact.email),
        Variable.withString(contact.phone),
        Variable<String>(contact.image),
        Variable<int>(contact.age),
        Variable<String>(contact.gender),
        Variable<String>(contact.address),
        Variable<String>(contact.city),
        Variable<String>(contact.state),
        Variable<String>(contact.country),
        Variable<String>(contact.company),
        Variable.withString(contact.syncStatus),
        Variable.withBool(contact.isDeleted),
        Variable.withInt(contact.createdAt.millisecondsSinceEpoch),
        Variable.withInt(contact.updatedAt.millisecondsSinceEpoch),
      ];

  Contact _contactFromRow(QueryRow row) => Contact(
        localId: row.read<String>('local_id'),
        remoteId: row.read<int?>('remote_id'),
        firstName: row.read<String>('first_name'),
        lastName: row.read<String>('last_name'),
        email: row.read<String>('email'),
        phone: row.read<String>('phone'),
        image: row.read<String?>('image_url'),
        age: row.read<int?>('age'),
        gender: row.read<String?>('gender'),
        address: row.read<String?>('address'),
        city: row.read<String?>('city'),
        state: row.read<String?>('state'),
        country: row.read<String?>('country'),
        company: row.read<String?>('company'),
        syncStatus: row.read<String>('sync_status'),
        isDeleted: row.read<int>('is_deleted') != 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            row.read<int>('created_at')),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            row.read<int>('updated_at')),
      );
}
