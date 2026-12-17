import 'dart:async';

import 'contact.dart';

abstract class ContactsRepository {
  Stream<List<Contact>> watchContacts();
  Future<List<Contact>> searchLocal(String query);
  Future<void> fetchNextPage({required int limit, required int skip});
  Future<void> refresh();
  Future<void> searchApi(String query);
  Future<void> create(Contact contact);
  Future<void> update(Contact contact);
  Future<void> delete(Contact contact);
  Future<Contact?> findByRemoteId(int remoteId);
  Future<List<Map<String, dynamic>>> pendingOperations();
}
