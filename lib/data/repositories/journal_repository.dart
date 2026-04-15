import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:myskinapp/data/models/journal_entry.dart';
import 'package:myskinapp/services/cloudinary_service.dart';

/// Clean, single-copy JournalRepository.
/// - Reads existing `photos` arrays from Firestore so previously-stored photos
///   continue to display in the UI.
/// - Does NOT perform any uploads or write photos to Firestore. `addPhoto` is
///   kept as a no-op for compatibility with existing UI calls.
class JournalRepository extends ChangeNotifier {
  final Map<String, JournalEntry> _entries = {}; // keyed by yyyy-MM-dd
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _fire = FirebaseFirestore.instance;
  final CloudinaryService _cloudinary = CloudinaryService();

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _journalSub;

  JournalRepository() {
    // react to auth changes to subscribe/unsubscribe to the user's journal
    _authSub = _auth.authStateChanges().listen((user) {
      _journalSub?.cancel();
      _entries.clear();
      if (user != null) {
        _subscribeToFirestore(user.uid);
      } else {
        notifyListeners();
      }
    });

    final user = _auth.currentUser;
    if (user != null) _subscribeToFirestore(user.uid);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _journalSub?.cancel();
    super.dispose();
  }

  void _subscribeToFirestore(String uid) {
    final col = _fire.collection('users').doc(uid).collection('journal');
    _journalSub = col.snapshots().listen((snap) {
      _entries.clear();
      for (final d in snap.docs) {
        final data = d.data();
        final dateIso = data['dateIso'] as String? ?? d.id;
        _entries[dateIso] = JournalEntry(
          dateIso: dateIso,
          checked: data['checked'] as bool? ?? false,
          photos:
              (data['photos'] as List<dynamic>?)?.cast<String>() ?? <String>[],
          title: data['title'] as String?,
          type: (data['type'] as String?) == 'recommendation'
              ? JournalEntryType.recommendation
              : JournalEntryType.daily,
          productIds: (data['productIds'] as List<dynamic>?)?.cast<String>() ??
              <String>[],
          recommendation:
              (data['recommendation'] as Map<String, dynamic>?) ?? null,
        );
      }
      notifyListeners();
    }, onError: (_) {
      // ignore errors for now
    });
  }

  Future<void> _writeEntryToFirestore(String uid, JournalEntry entry) async {
    final doc = _fire
        .collection('users')
        .doc(uid)
        .collection('journal')
        .doc(entry.dateIso);
    await doc.set({
      'dateIso': entry.dateIso,
      'checked': entry.checked,
      // photos intentionally not written by this repo
      'title': entry.title,
      'type': entry.type == JournalEntryType.recommendation
          ? 'recommendation'
          : 'daily',
      'productIds': entry.productIds,
      if (entry.recommendation != null) 'recommendation': entry.recommendation,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _removeEntryFromFirestore(String uid, String dateIso) async {
    final doc =
        _fire.collection('users').doc(uid).collection('journal').doc(dateIso);
    await doc.delete();
  }

  List<JournalEntry> lastDays(int n) {
    final now = DateTime.now();
    return List.generate(n, (i) {
      final day = now.subtract(Duration(days: i));
      final key = day.toIso8601String().split('T').first;
      return _entries[key] ?? JournalEntry(dateIso: key, checked: false);
    });
  }

  void changeDate(String oldDateIso, String newDateIso) {
    if (oldDateIso == newDateIso) return;
    final current = _entries[oldDateIso];
    if (current == null) return;
    final target = _entries[newDateIso];
    if (target == null) {
      final moved = JournalEntry(
        dateIso: newDateIso,
        checked: current.checked,
        photos: List.from(current.photos),
        title: current.title,
        type: current.type,
        productIds: List.from(current.productIds),
        recommendation: current.recommendation,
      );
      _entries[newDateIso] = moved;
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        _writeEntryToFirestore(uid, moved);
        _removeEntryFromFirestore(uid, oldDateIso);
      }
    } else {
      final mergedPhotos = List<String>.from(target.photos);
      for (final p in current.photos) {
        if (!mergedPhotos.contains(p)) mergedPhotos.add(p);
      }
      final mergedProducts = List<String>.from(target.productIds);
      for (final pid in current.productIds) {
        if (!mergedProducts.contains(pid)) mergedProducts.add(pid);
      }
      final mergedTitle = target.title ?? current.title;
      final merged = JournalEntry(
        dateIso: newDateIso,
        checked: target.checked || current.checked,
        photos: mergedPhotos,
        title: mergedTitle,
        type: target.type == JournalEntryType.recommendation ||
                current.type == JournalEntryType.recommendation
            ? JournalEntryType.recommendation
            : target.type,
        productIds: mergedProducts,
        recommendation: target.recommendation ?? current.recommendation,
      );
      _entries[newDateIso] = merged;
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        _writeEntryToFirestore(uid, merged);
        _removeEntryFromFirestore(uid, oldDateIso);
      }
    }
    _entries.remove(oldDateIso);
    notifyListeners();
  }

  Future<void> deleteEntry(String dateIso) async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _removeEntryFromFirestore(uid, dateIso);
    }
    _entries.remove(dateIso);
    notifyListeners();
  }

  void toggle(String dateIso) {
    final current = _entries[dateIso]?.checked ?? false;
    final existingPhotos = _entries[dateIso]?.photos;
    final entry = JournalEntry(
        dateIso: dateIso, checked: !current, photos: existingPhotos);
    _entries[dateIso] = entry;
    notifyListeners();
    final uid = _auth.currentUser?.uid;
    if (uid != null) _writeEntryToFirestore(uid, entry);
  }

  /// Launches an image picker, uploads the selected image to Cloudinary,
  /// appends the returned https URL to the Firestore document's `photos` array, and
  /// updates the in-memory cache so the UI updates immediately.
  Future<void> addPhoto(String dateIso,
      {void Function(double)? onProgress,
      void Function(String)? onStatus}) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not signed in');

    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return; // user cancelled

    try {
      debugPrint(
          'JournalRepository.addPhoto: picked file=${file.name} path=${file.path}');

      // Start upload and guard with a timeout so it doesn't hang indefinitely.
      debugPrint('JournalRepository.addPhoto: starting Cloudinary upload');
      final url = await _cloudinary
          .uploadXFile(
        file,
        folder: 'journal/$uid/$dateIso',
        onProgress: onProgress,
        onStatus: onStatus,
      )
          .timeout(const Duration(seconds: 60), onTimeout: () {
        throw Exception('Upload timed out after 60s. Check network.');
      });
      debugPrint('JournalRepository.addPhoto: upload finished url=$url');

      // Append to Firestore (also guarded by timeout)
      final doc =
          _fire.collection('users').doc(uid).collection('journal').doc(dateIso);
      debugPrint('JournalRepository.addPhoto: saving photo url to firestore');
      await doc.set({
        'photos': FieldValue.arrayUnion([url])
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 20),
          onTimeout: () {
        throw Exception('Saving photo metadata timed out.');
      });

      // Update in-memory
      final existing = _entries[dateIso];
      if (existing == null) {
        _entries[dateIso] =
            JournalEntry(dateIso: dateIso, checked: false, photos: [url]);
      } else {
        final photos = List<String>.from(existing.photos);
        photos.add(url);
        _entries[dateIso] = JournalEntry(
          dateIso: existing.dateIso,
          checked: existing.checked,
          photos: photos,
          title: existing.title,
          type: existing.type,
          productIds: List.from(existing.productIds),
          recommendation: existing.recommendation,
        );
      }
      notifyListeners();
    } on FirebaseException catch (fe) {
      debugPrint(
          'JournalRepository.addPhoto FirebaseException: ${fe.code} ${fe.message}');
      // Normalize cancellation into a friendly message and avoid
      // exposing raw Firebase error codes to end users.
      if (fe.code == 'canceled') {
        throw Exception('Upload interrupted (canceled).');
      }
      throw Exception('Upload failed: ${fe.message ?? fe.toString()}');
    } catch (e, st) {
      debugPrint('JournalRepository.addPhoto failed: ${e.toString()}\n$st');
      throw Exception('Upload failed: ${e.toString()}');
    }
  }

  int streak() {
    int s = 0;
    for (final e in lastDays(365)) {
      if (e.checked)
        s += 1;
      else
        break;
    }
    return s;
  }

  /// Create a recommendation entry and save it.
  /// Called by the Quiz flow to persist recommended products into the journal.
  Future<void> addRecommendation(
      {required String title,
      required List<String> productIds,
      Map<String, dynamic>? recommendation}) async {
    final dateIso = DateTime.now().toIso8601String().split('T').first;
    final entry = JournalEntry(
      dateIso: dateIso,
      checked: false,
      photos: <String>[],
      title: title,
      type: JournalEntryType.recommendation,
      productIds: List<String>.from(productIds),
      recommendation: recommendation,
    );

    // Update in-memory cache and notify UI immediately
    _entries[dateIso] = entry;
    notifyListeners();

    // Persist to Firestore if signed in
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await _writeEntryToFirestore(uid, entry);
      } catch (e) {
        debugPrint('Failed to save recommendation to Firestore: $e');
      }
    }
  }
}
