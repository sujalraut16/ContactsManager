import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/contact.dart';
import '../providers/app_providers.dart';
import '../widgets/contact_form.dart';

class EditContactScreen extends ConsumerWidget {
  const EditContactScreen({required this.contact, super.key});

  final Contact contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit contact')),
      body: ContactForm(
        initial: contact,
        onSubmit: (Contact updated) async {
          await ref.read(contactsProvider.notifier).update(updated);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Contact updated locally')),
            );
          }
        },
      ),
    );
  }
}
