import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:myskinapp/features/consultation/consultation_screen.dart';
import 'package:myskinapp/features/home/home_screen.dart';
import 'package:myskinapp/features/home/signin.dart';
import 'package:myskinapp/features/home/splash_screen.dart';
import 'package:myskinapp/features/journal/journal_screen.dart';
import 'package:myskinapp/features/products/product_detail_screen.dart';
import 'package:myskinapp/features/products/products_screen.dart';
import 'package:myskinapp/features/user/ai_coach_screen.dart';
import 'package:myskinapp/features/user/profile_editor_screen.dart';
import 'package:myskinapp/features/settings/settings_screen.dart';
import 'package:myskinapp/features/doctor/doctor_dashboard.dart';
import 'package:myskinapp/features/admin/admin_screen.dart';
import 'package:myskinapp/features/admin/admin_products_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createRouter(WidgetRef ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable:
        GoRouterRefreshStream(FirebaseAuth.instance.authStateChanges()),
    redirect: (context, state) async {
      // Get current user from Firebase Auth (persists automatically)
      final user = FirebaseAuth.instance.currentUser;
      final isLoggedIn = user != null;

      final loggingIn = state.matchedLocation == '/auth';
      final onSplash = state.matchedLocation == '/splash';

      // Allow splash screen to always show
      if (onSplash) return null;

      // Not logged in - redirect to auth unless already there
      if (!isLoggedIn && !loggingIn) return '/auth';

      // If on auth screen and logged in, fetch role and redirect to correct dashboard
      if (isLoggedIn && loggingIn) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
          final role = doc.data()?['role'] as String?;

          debugPrint('App restart - User role: $role');

          if (role == 'doctor') return '/doctor';
          if (role == 'admin') return '/admin';
          return '/home'; // Default for regular users
        } catch (e) {
          debugPrint('Error loading role on restart: $e');
          return '/home'; // Fallback to home on error
        }
      }

      // For navigation within app: if trying to go to home, check role and redirect
      if (isLoggedIn && state.matchedLocation == '/home') {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
          final role = doc.data()?['role'] as String?;

          if (role == 'doctor') return '/doctor';
          if (role == 'admin') return '/admin';
        } catch (e) {
          // If error loading role, let them go to home
        }
      }

      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
      GoRoute(path: '/auth', builder: (c, s) => const SignInScreen()),
      GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
      // Route retained for backward compatibility; now opens SKin AI
      GoRoute(path: '/quiz', builder: (c, s) => const AICoachScreen()),
      GoRoute(path: '/ai', builder: (c, s) => const AICoachScreen()),
      GoRoute(
          path: '/profile/edit',
          builder: (c, s) => const ProfileEditorScreen()),
      GoRoute(path: '/products', builder: (c, s) => ProductsScreen()),
      GoRoute(
          path: '/products/:id',
          builder: (c, s) {
            final id = s.pathParameters['id']!;
            return ProductDetailScreen(productId: id);
          }),
      GoRoute(path: '/journal', builder: (c, s) => const JournalScreen()),
      GoRoute(
          path: '/consultation', builder: (c, s) => const ConsultationScreen()),
      GoRoute(path: '/doctor', builder: (c, s) => const DoctorDashboard()),
      GoRoute(path: '/admin', builder: (c, s) => const AdminScreen()),
      GoRoute(
          path: '/admin/products',
          builder: (c, s) => const AdminProductsScreen()),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
    ],
  );
}

// A helper to bridge Riverpod to GoRouter refresh
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(this._stream) {
    _sub = _stream.listen((_) => notifyListeners());
  }
  final Stream<dynamic> _stream;
  late final StreamSubscription<dynamic> _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
