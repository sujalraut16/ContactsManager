import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/contact.dart';
import '../providers/app_providers.dart';

class ContactsListScreen extends ConsumerStatefulWidget {
  const ContactsListScreen({super.key});

  @override
  ConsumerState<ContactsListScreen> createState() => _ContactsListScreenState();
}

class _ContactsListScreenState extends ConsumerState<ContactsListScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >
        _scrollController.position.maxScrollExtent - 500) {
      ref.read(contactsProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(contactsProvider);
    final connectivity = ref.watch(connectivityProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(
            tooltip: 'Synchronization status',
            onPressed: () => context.push('/sync'),
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/contact/add'),
        icon: const Icon(Icons.person_add),
        label: const Text('Add'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                key: const Key('contact-search'),
                onChanged: ref.read(contactsProvider.notifier).setSearch,
                decoration: InputDecoration(
                  hintText: 'Search name or email',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: state.searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: ref.read(contactsProvider.notifier).clearSearch,
                          icon: const Icon(Icons.clear),
                        )
                      : null,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            _ConnectionBanner(connectivity: connectivity),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(child: Text(state.error!, maxLines: 2)),
                    TextButton(
                      onPressed: () => ref.read(contactsProvider.notifier).loadInitial(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: ref.read(contactsProvider.notifier).refresh,
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state.contacts.isEmpty
                        ? const _EmptyContacts()
                        : ListView.builder(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: state.contacts.length +
                                (state.isLoadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == state.contacts.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(child: CircularProgressIndicator()),
                                );
                              }
                              return _ContactTile(contact: state.contacts[index]);
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({required this.connectivity});

  final AsyncValue<bool> connectivity;

  @override
  Widget build(BuildContext context) {
    final online = connectivity.asData?.value ?? true;
    if (online) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text('Offline mode - changes are saved locally'),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.contact});

  final Contact contact;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        leading: CircleAvatar(
          radius: 27,
          backgroundImage:
              contact.image != null ? CachedNetworkImageProvider(contact.image!) : null,
          child: contact.image == null
              ? Text(contact.firstName.isEmpty ? '?' : contact.firstName[0].toUpperCase())
              : null,
        ),
        title: Text(
          contact.fullName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(contact.email, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(contact.phone, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              contact.syncStatus == 'synced'
                  ? 'Synced'
                  : contact.syncStatus == 'failed'
                      ? 'Failed'
                      : 'Pending',
              style: TextStyle(
                color: contact.syncStatus == 'synced'
                    ? Colors.green
                    : contact.syncStatus == 'failed'
                        ? Colors.red
                        : Colors.orange,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        onTap: () => context.push('/contact/${contact.localId}', extra: contact),
      ),
    );
  }
}

class _EmptyContacts extends StatelessWidget {
  const _EmptyContacts();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 120),
        Icon(Icons.people_outline, size: 64, color: Colors.grey),
        SizedBox(height: 12),
        Center(child: Text('No contacts yet')),
        SizedBox(height: 6),
        Center(child: Text('Pull to refresh or add a contact')),
      ],
    );
  }
}
