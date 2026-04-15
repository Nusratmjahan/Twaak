import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Anonymous analytics'),
            value: true,
            onChanged: (_) {},
          ),
          ListTile(
            title: const Text('Export my data'),
            subtitle: const Text('Download a JSON export (stub)'),
            trailing: const Icon(Icons.download),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Export started (stub)')),
            ),
          ),
          ListTile(
            title: const Text('Delete my data'),
            subtitle: const Text('Request deletion (stub)'),
            trailing: const Icon(Icons.delete_outline),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Deletion requested (stub)')),
            ),
          ),
          ListTile(
            title: const Text('Sign out'),
            trailing: const Icon(Icons.logout),
            onTap: () async {
              final router = GoRouter.of(context);
              // Inform the user we're signing out
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Signing out...')));
              try {
                // Sign out from Firebase - auth streams will auto-update
                await FirebaseAuth.instance.signOut();
              } catch (e) {
                // Show error
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Sign out failed: $e')));
                return;
              }

              // Firebase Auth state changes will automatically trigger navigation
              // No need to manually clear state - streams handle it

              // Navigate to auth screen using the root router
              try {
                router.go('/auth');
              } catch (e) {
                // Fallback
                if (context.mounted) {
                  Navigator.of(context)
                      .pushNamedAndRemoveUntil('/auth', (route) => false);
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
