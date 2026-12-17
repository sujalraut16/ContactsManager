import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class AppDatabase extends GeneratedDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? LazyDatabase(() async {
          final directory = await getApplicationDocumentsDirectory();
          return NativeDatabase(File('${directory.path}/contacts.sqlite'));
        }));

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await customStatement('''
CREATE TABLE contacts (
  local_id TEXT PRIMARY KEY,
  remote_id INTEGER,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  email TEXT NOT NULL,
  phone TEXT NOT NULL,
  image_url TEXT,
  age INTEGER,
  gender TEXT,
  address TEXT,
  city TEXT,
  state TEXT,
  country TEXT,
  company TEXT,
  sync_status TEXT NOT NULL DEFAULT 'synced',
  is_deleted INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)
''');
          await customStatement('''
CREATE TABLE sync_queue (
  id TEXT PRIMARY KEY,
  contact_id TEXT NOT NULL,
  operation TEXT NOT NULL,
  payload TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  retry_count INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  created_at INTEGER NOT NULL,
  next_retry_at INTEGER
)
''');
          await customStatement(
              'CREATE INDEX idx_contacts_updated ON contacts(updated_at DESC)');
          await customStatement(
              'CREATE INDEX idx_sync_queue_status ON sync_queue(status)');
        },
      );

  Future<void> closeDatabase() => close();
}
