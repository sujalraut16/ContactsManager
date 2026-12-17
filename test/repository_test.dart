import 'package:contacts_manager/data/database/app_database.dart';
import 'package:contacts_manager/data/remote/users_api.dart';
import 'package:contacts_manager/data/repositories/contacts_repository_impl.dart';
import 'package:contacts_manager/domain/contact.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockUsersApi extends Mock implements UsersApi {}

void main() {
  late AppDatabase db;
  late MockUsersApi api;
  late ContactsRepositoryImpl repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = MockUsersApi();
    repository = ContactsRepositoryImpl(db, api);
  });

  tearDown(() => db.close());

  test('offline create persists contact and pending CREATE operation', () async {
    final contact = Contact(
      localId: 'unused',
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '123456789',
    );

    await repository.create(contact);

    final local = await repository.searchLocal('');
    final queue = await repository.pendingOperations();
    expect(local, hasLength(1));
    expect(local.single.syncStatus, 'pending');
    expect(queue, hasLength(1));
    expect(queue.single['operation'], 'CREATE');
  });

  test('editing a pending create consolidates the queue operation', () async {
    final contact = Contact(
      localId: 'unused',
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '123456789',
    );
    await repository.create(contact);
    final created = (await repository.searchLocal('')).single;

    await repository.update(created.copyWith(firstName: 'Augusta'));

    final local = await repository.searchLocal('');
    final queue = await repository.pendingOperations();
    expect(local.single.firstName, 'Augusta');
    expect(queue, hasLength(1));
    expect(queue.single['operation'], 'CREATE');
  });

  test('fetchNextPage inserts API contacts without duplicates', () async {
    when(() => api.getUsers(limit: 10, skip: 0)).thenAnswer(
      (_) async => {
        'users': [
          {
            'id': 1,
            'firstName': 'Test',
            'lastName': 'User',
            'email': 'test@example.com',
            'phone': '123456789',
          },
        ],
      },
    );

    await repository.fetchNextPage(limit: 10, skip: 0);
    await repository.fetchNextPage(limit: 10, skip: 0);

    expect(await repository.searchLocal(''), hasLength(1));
  });
}
