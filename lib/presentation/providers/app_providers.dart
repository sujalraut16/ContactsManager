import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/remote/users_api.dart';
import '../../data/repositories/contacts_repository_impl.dart';
import '../../data/services/sync_service.dart';
import '../../domain/contact.dart';
import '../../domain/repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final usersApiProvider = Provider<UsersApi>((ref) => UsersApi());

final contactsRepositoryProvider = Provider<ContactsRepository>((ref) {
  return ContactsRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(usersApiProvider),
  );
});

final connectivityProvider =
    StreamProvider<bool>((ref) => Connectivity().onConnectivityChanged.map(
          (results) => results.any((result) => result != ConnectivityResult.none),
        ));

final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    db: ref.watch(appDatabaseProvider),
    api: ref.watch(usersApiProvider),
  );
  service.start();
  ref.onDispose(service.dispose);
  return service;
});

final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final service = ref.watch(syncServiceProvider);
  return service.statusStream;
});

class ContactsState {
  const ContactsState({
    this.contacts = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.searchQuery = '',
  });

  final List<Contact> contacts;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String searchQuery;

  ContactsState copyWith({
    List<Contact>? contacts,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    String? searchQuery,
  }) =>
      ContactsState(
        contacts: contacts ?? this.contacts,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        error: clearError ? null : error ?? this.error,
        searchQuery: searchQuery ?? this.searchQuery,
      );
}

class ContactsNotifier extends Notifier<ContactsState> {
  StreamSubscription<List<Contact>>? _subscription;
  Timer? _searchTimer;
  int _skip = 0;
  bool _hasMore = true;
  bool _loading = false;

  @override
  ContactsState build() {
    final repository = ref.watch(contactsRepositoryProvider);
    _subscription ??= repository.watchContacts().listen((contacts) {
      if (state.searchQuery.isNotEmpty) return;
      state = state.copyWith(contacts: contacts);
    });
    ref.onDispose(() {
      _subscription?.cancel();
      _searchTimer?.cancel();
    });
    Future.microtask(_initialLoad);
    return const ContactsState(isLoading: true);
  }

  Future<void> _initialLoad() async {
    await loadInitial();
  }

  Future<void> loadInitial() async {
    if (_loading) return;
    _loading = true;
    state = state.copyWith(isLoading: true, clearError: true);
    _skip = 0;
    _hasMore = true;
    try {
      final connected = await ref.read(connectivityProvider.future);
      if (connected) {
        await ref.read(contactsRepositoryProvider).fetchNextPage(limit: 10, skip: 0);
        _skip = 10;
      }
      final contacts = await ref.read(contactsRepositoryProvider).searchLocal('');
      state = state.copyWith(
        contacts: contacts,
        isLoading: false,
        clearError: true,
      );
    } catch (error) {
      final contacts = await ref.read(contactsRepositoryProvider).searchLocal('');
      state = state.copyWith(
        contacts: contacts,
        isLoading: false,
        error: error.toString(),
      );
    } finally {
      _loading = false;
    }
  }

  Future<void> refresh() async {
    _skip = 0;
    _hasMore = true;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(contactsRepositoryProvider).refresh();
      _skip = 10;
      final contacts = await ref.read(contactsRepositoryProvider).searchLocal('');
      state = state.copyWith(contacts: contacts, isLoading: false);
    } catch (error) {
      state = state.copyWith(isLoading: false, error: error.toString());
    }
  }

  Future<void> loadMore() async {
    if (_loading || state.isLoadingMore || !_hasMore || state.searchQuery.isNotEmpty) return;
    _loading = true;
    state = state.copyWith(isLoadingMore: true);
    try {
      await ref.read(contactsRepositoryProvider).fetchNextPage(limit: 10, skip: _skip);
      _skip += 10;
      final contacts = await ref.read(contactsRepositoryProvider).searchLocal('');
      if (contacts.length < _skip) _hasMore = false;
      state = state.copyWith(contacts: contacts, isLoadingMore: false);
    } catch (error) {
      state = state.copyWith(isLoadingMore: false, error: error.toString());
    } finally {
      _loading = false;
    }
  }

  void setSearch(String query) {
    _searchTimer?.cancel();
    state = state.copyWith(searchQuery: query);
    if (query.trim().isEmpty) {
      loadInitial();
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 350), () => search(query));
  }

  Future<void> search(String query) async {
    final local = await ref.read(contactsRepositoryProvider).searchLocal(query);
    if (state.searchQuery == query) {
      state = state.copyWith(contacts: local, clearError: true);
    }
    try {
      final connected = await ref.read(connectivityProvider.future);
      if (connected) {
        await ref.read(contactsRepositoryProvider).searchApi(query);
        final remote = await ref.read(contactsRepositoryProvider).searchLocal(query);
        if (state.searchQuery == query) {
          state = state.copyWith(contacts: remote);
        }
      }
    } catch (error) {
      if (state.searchQuery == query) {
        state = state.copyWith(error: 'Search service unavailable');
      }
    }
  }

  Future<void> create(Contact contact) =>
      ref.read(contactsRepositoryProvider).create(contact);

  Future<void> update(Contact contact) =>
      ref.read(contactsRepositoryProvider).update(contact);

  Future<void> delete(Contact contact) =>
      ref.read(contactsRepositoryProvider).delete(contact);

  void clearSearch() {
    _searchTimer?.cancel();
    state = state.copyWith(searchQuery: '');
    loadInitial();
  }
}

final contactsProvider =
    NotifierProvider<ContactsNotifier, ContactsState>(ContactsNotifier.new);
