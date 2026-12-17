import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/contact.dart';
import '../providers/app_providers.dart';

class ContactDetailsScreen extends ConsumerWidget {
  const ContactDetailsScreen({required this.contact, super.key});

  final Contact contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact details'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            onPressed: () => context.push('/contact/${contact.localId}/edit', extra: contact),
            icon: const Icon(Icons.edit),
          ),
          IconButton(
            tooltip: 'Delete',
            onPressed: () => _confirmDelete(context, ref),
            icon: const Icon(Icons.delete),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 52,
              backgroundImage: contact.image == null
                  ? null
                  : CachedNetworkImageProvider(contact.image!),
              child: contact.image == null
                  ? Text(
                      contact.fullName.isEmpty ? '?' : contact.fullName[0].toUpperCase(),
                      style: const TextStyle(fontSize: 36),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              contact.fullName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          const SizedBox(height: 20),
          _InfoCard(items: [
            _InfoItem(Icons.email_outlined, 'Email', contact.email),
            _InfoItem(Icons.phone_outlined, 'Phone', contact.phone),
            if (contact.age != null)
              _InfoItem(Icons.cake_outlined, 'Age', contact.age.toString()),
            if (contact.gender != null && contact.gender!.isNotEmpty)
              _InfoItem(Icons.person_outline, 'Gender', contact.gender!),
          ]),
          const SizedBox(height: 12),
          _InfoCard(items: [
            _InfoItem(Icons.location_on_outlined, 'Address', contact.address),
            _InfoItem(Icons.location_city_outlined, 'City', contact.city),
            _InfoItem(Icons.map_outlined, 'State', contact.state),
            _InfoItem(Icons.public_outlined, 'Country', contact.country),
            _InfoItem(Icons.business_outlined, 'Company', contact.company),
          ]),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                contact.syncStatus == 'synced'
                    ? Icons.cloud_done
                    : contact.syncStatus == 'failed'
                        ? Icons.error
                        : Icons.cloud_queue,
              ),
              title: Text(
                contact.syncStatus == 'synced'
                    ? 'Synced'
                    : contact.syncStatus == 'failed'
                        ? 'Sync failed'
                        : 'Sync pending',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete contact?'),
        content: Text('Remove ${contact.fullName} from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(contactsProvider.notifier).delete(contact);
    if (context.mounted) context.go('/');
  }
}

class _InfoItem {
  const _InfoItem(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String? value;
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.items});

  final List<_InfoItem> items;

  @override
  Widget build(BuildContext context) {
    final visible = items.where((item) =>
        item.value != null && item.value!.trim().isNotEmpty).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: visible
            .map(
              (item) => ListTile(
                leading: Icon(item.icon),
                title: Text(item.label),
                subtitle: Text(item.value!),
              ),
            )
            .toList(),
      ),
    );
  }
}
