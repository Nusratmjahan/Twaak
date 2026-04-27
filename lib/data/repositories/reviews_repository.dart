import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class Review {
  Review({
    required this.productId,
    required this.author,
    required this.text,
    this.rating = 0,
  });

  final String productId;
  final String author;
  final String text;
  final int rating; // 0..5

  factory Review.fromMap(Map<String, dynamic> map,
      {required String productId}) {
    return Review(
      productId: productId,
      author: (map['author'] as String?) ?? 'Anonymous',
      text: (map['text'] as String?) ?? '',
      rating: (map['rating'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReviewsRepository extends ChangeNotifier {
  final FirebaseFirestore _fire = FirebaseFirestore.instance;
  final Map<String, List<Review>> _byProduct = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _subs = {};

  @override
  void dispose() {
    for (final sub in _subs.values) {
      sub.cancel();
    }
    _subs.clear();
    super.dispose();
  }

  List<Review> forProduct(String productId) {
    _ensureSubscribed(productId);
    return List.unmodifiable(_byProduct[productId] ?? const <Review>[]);
  }

  Future<void> add(Review r) async {
    final productRef = _fire.collection('products').doc(r.productId);
    final reviewsRef = productRef.collection('reviews');
    final reviewRef = reviewsRef.doc();

    await _fire.runTransaction((tx) async {
      final snap = await tx.get(productRef);
      final data = snap.data() ?? <String, dynamic>{};
      final oldCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
      final oldAvg = (data['ratingAvg'] as num?)?.toDouble() ?? 0.0;
      final newCount = oldCount + 1;
      final newAvg = ((oldAvg * oldCount) + r.rating) / newCount;

      tx.set(reviewRef, {
        'author': r.author,
        'text': r.text,
        'rating': r.rating,
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.set(
          productRef,
          {
            'ratingCount': newCount,
            'ratingAvg': newAvg,
          },
          SetOptions(merge: true));
    });
  }

  // Simple average rating from currently loaded reviews
  double average(String productId) {
    final list = _byProduct[productId];
    if (list == null || list.isEmpty) return 0.0;
    final sum = list.fold<int>(0, (p, e) => p + e.rating);
    return sum / list.length;
  }

  void _ensureSubscribed(String productId) {
    if (_subs.containsKey(productId)) return;

    _subs[productId] = _fire
        .collection('products')
        .doc(productId)
        .collection('reviews')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snap) {
      _byProduct[productId] = snap.docs
          .map((d) => Review.fromMap(d.data(), productId: productId))
          .toList();
      notifyListeners();
    }, onError: (error, stackTrace) {
      debugPrint('ReviewsRepository stream error for $productId: $error');
    });
  }
}
