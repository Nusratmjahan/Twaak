import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'admin_products_screen.dart';

/// Quick Admin screen for Option A prototype.
/// Approved admin emails (hard-coded here) may promote users to 'doctor'.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final _fire = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  // For production use custom claims or a server-side admin list. Here we
  // consult the user's Firestore document at `users/{uid}` and read the
  // `role` field so promoting a user in the UI immediately grants access.

  @override
  Widget build(BuildContext context) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const Center(child: Text('Please sign in to access admin.')),
      );
    }

    // Watch current user's doc to determine role.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _fire.collection('users').doc(uid).snapshots(),
      builder: (ctx, meSnap) {
        if (meSnap.hasError)
          return Scaffold(
              appBar: AppBar(title: const Text('Admin')),
              body: Center(child: Text('Error: ${meSnap.error}')));
        if (!meSnap.hasData)
          return Scaffold(
              appBar: AppBar(title: const Text('Admin')),
              body: const Center(child: CircularProgressIndicator()));
        final data = meSnap.data!.data();
        final myRole = (data?['role'] as String?) ?? 'user';
        if (myRole != 'admin') {
          return Scaffold(
            appBar: AppBar(title: const Text('Admin')),
            body: const Center(child: Text('Access denied.')),
          );
        }

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop) return;

            final shouldLogout = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Sign Out'),
                content: const Text('Do you want to sign out and exit?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Sign Out'),
                  ),
                ],
              ),
            );

            if (shouldLogout == true) {
              await _auth.signOut();
              // Auth state streams will automatically update and redirect to /auth
              // No need to manually clear state or navigate
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Admin'),
              actions: [
                IconButton(
                  tooltip: 'Products',
                  icon: const Icon(Icons.inventory_2),
                  onPressed: () {
                    try {
                      context.push('/admin/products');
                    } catch (_) {
                      // Fallback
                      Navigator.push<Widget>(
                          context,
                          MaterialPageRoute<Widget>(
                              builder: (_) => const AdminProductsScreen()));
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings),
                  onPressed: () {
                    try {
                      context.push('/settings');
                    } catch (_) {
                      // Settings screen exists in routes; use Navigator as a fallback
                      Navigator.pushNamed(context, '/settings');
                    }
                  },
                ),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'logout') {
                      await _auth.signOut();
                      // Auth state will automatically redirect via router
                      if (mounted) {
                        try {
                          context.go('/auth');
                        } catch (_) {
                          // Fallback
                          Navigator.pushNamedAndRemoveUntil(
                              context, '/auth', (route) => false);
                        }
                      }
                    }
                  },
                  itemBuilder: (ctx) => const [
                    PopupMenuItem(value: 'logout', child: Text('Logout')),
                  ],
                ),
              ],
            ),
            body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _fire
                  .collection('users')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError)
                  return Center(child: Text('Error: ${snap.error}'));
                if (!snap.hasData)
                  return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs;
                if (docs.isEmpty)
                  return const Center(child: Text('No users found'));
                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final data = d.data();
                    final email = (data['email'] as String?) ?? '—';
                    final role = (data['role'] as String?) ?? 'user';
                    return ListTile(
                      title: Text(email),
                      subtitle: Text('role: $role'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (choice) async {
                          if (choice == 'make_doctor') {
                            await _fire.collection('users').doc(d.id).update({
                              'role': 'doctor',
                              'roleUpdatedBy': _auth.currentUser?.email,
                              'roleUpdatedAt': FieldValue.serverTimestamp(),
                            });
                            if (mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Promoted to doctor')));
                          } else if (choice == 'make_admin') {
                            await _fire.collection('users').doc(d.id).update({
                              'role': 'admin',
                              'roleUpdatedBy': _auth.currentUser?.email,
                              'roleUpdatedAt': FieldValue.serverTimestamp(),
                            });
                            if (mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Promoted to admin')));
                          } else if (choice == 'make_user') {
                            await _fire.collection('users').doc(d.id).update({
                              'role': 'user',
                              'roleUpdatedBy': _auth.currentUser?.email,
                              'roleUpdatedAt': FieldValue.serverTimestamp(),
                            });
                            if (mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Set role to user')));
                          }
                        },
                        itemBuilder: (ctx) => [
                          if (role != 'doctor')
                            const PopupMenuItem(
                                value: 'make_doctor',
                                child: Text('Promote to doctor')),
                          if (role != 'admin')
                            const PopupMenuItem(
                                value: 'make_admin',
                                child: Text('Promote to admin')),
                          if (role != 'user')
                            const PopupMenuItem(
                                value: 'make_user', child: Text('Set to user')),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => Navigator.push<Widget>(
                  context,
                  MaterialPageRoute<Widget>(
                      builder: (_) => const AdminProductsScreen())),
              icon: const Icon(Icons.inventory_2),
              label: const Text('Products'),
            ),
          ),
        );
      },
    );
  }
}
