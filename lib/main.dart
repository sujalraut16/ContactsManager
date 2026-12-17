import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'presentation/providers/app_providers.dart';

void main() {
  runApp(const ProviderScope(child: ContactsApp()));
}

class ContactsApp extends ConsumerWidget {
  const ContactsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    ref.watch(syncServiceProvider);
    return MaterialApp.router(
      title: 'Offline Contacts',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF246BFD),
        ),
      ),
      routerConfig: router,
    );
  }
}
