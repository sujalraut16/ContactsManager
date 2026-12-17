import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/contact.dart';
import '../providers/app_providers.dart';
import '../widgets/contact_form.dart';

class AddContactScreen extends ConsumerWidget {
  const AddContactScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add contact')),
      body: ContactForm(
        onSubmit: (Contact contact) async {
          await ref.read(contactsProvider.notifier).create(contact);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Contact saved locally')),
            );
          }
        },
      ),
    );
  }
}
