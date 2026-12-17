import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/contact.dart';
import '../../presentation/screens/add_contact_screen.dart';
import '../../presentation/screens/contact_details_screen.dart';
import '../../presentation/screens/contacts_list_screen.dart';
import '../../presentation/screens/edit_contact_screen.dart';
import '../../presentation/screens/sync_status_screen.dart';

final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const ContactsListScreen(),
        ),
        GoRoute(
          path: '/contact/add',
          builder: (_, __) => const AddContactScreen(),
        ),
        GoRoute(
          path: '/contact/:id',
          builder: (context, state) {
            final contact = state.extra as Contact?;
            if (contact == null) {
              return const Scaffold(
                body: Center(child: Text('Contact not found')),
              );
            }
            return ContactDetailsScreen(contact: contact);
          },
        ),
        GoRoute(
          path: '/contact/:id/edit',
          builder: (context, state) {
            final contact = state.extra as Contact?;
            if (contact == null) {
              return const Scaffold(
                body: Center(child: Text('Contact not found')),
              );
            }
            return EditContactScreen(contact: contact);
          },
        ),
        GoRoute(
          path: '/sync',
          builder: (_, __) => const SyncStatusScreen(),
        ),
      ],
    ));
