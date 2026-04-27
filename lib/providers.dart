// lib/providers.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:myskinapp/data/models/skin_profile.dart';
import 'package:myskinapp/data/repositories/journal_repository.dart';
import 'package:myskinapp/data/repositories/products_repository.dart';
import 'package:myskinapp/data/repositories/reviews_repository.dart';
import 'package:myskinapp/services/recommender_service.dart';

// Firebase Auth state stream - automatically persists across app restarts
final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// Current user provider - returns User or null
final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.when(
    data: (user) => user,
    loading: () => null,
    error: (_, __) => null,
  );
});

// Current user's role - automatically loaded from Firestore when user exists
final currentUserRoleProvider = StreamProvider<String?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return Stream.value(null);
  }

  // Watch Firestore document for real-time role updates
  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((snapshot) {
    if (!snapshot.exists) return null;
    final data = snapshot.data();
    return data?['role'] as String?;
  });
});

// Skin profile from quiz
final skinProfileProvider = StateProvider<SkinProfile?>((ref) => null);

// Repositories
final productsRepoProvider =
    ChangeNotifierProvider<ProductsRepository>((ref) => ProductsRepository());
final journalRepoProvider =
    ChangeNotifierProvider<JournalRepository>((ref) => JournalRepository());
final reviewsRepoProvider =
    ChangeNotifierProvider<ReviewsRepository>((ref) => ReviewsRepository());

// Services
final recommenderProvider =
    Provider<RecommenderService>((ref) => RecommenderService());

// Consultations stream - shows user's consultations
final consultationsStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return Stream.value([]);
  }

  return FirebaseFirestore.instance
      .collection('consultations')
      .where('uid', isEqualTo: user.uid)
      .snapshots()
      .map((snapshot) =>
          snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
});

// AI Coach history - shows user's AI recommendations from journal
final aiCoachHistoryProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return Stream.value([]);
  }

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('journal')
      .where('type', isEqualTo: 'recommendation')
      .snapshots()
      .map((snapshot) =>
          snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
});
