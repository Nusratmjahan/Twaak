import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:myskinapp/data/models/product.dart';

/// Firestore-backed products repository. Documents are stored under
/// `products/{productId}` with fields matching the Product model.
class ProductsRepository extends ChangeNotifier {
  final FirebaseFirestore _fire = FirebaseFirestore.instance;
  final List<Product> _products = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  ProductsRepository() {
    _sub = _fire.collection('products').snapshots().listen((snap) {
      _products.clear();
      for (final d in snap.docs) {
        try {
          final data = d.data();

          // imageUrl can be stored as a String or a List in some datasets.
          // Normalize to a single String (prefer the first non-empty string).
          String? imageUrl;
          final dynamic imageField = data['imageUrl'];
          if (imageField is String) {
            imageUrl = imageField.isNotEmpty ? imageField : null;
          } else if (imageField is List) {
            final List<dynamic> list = imageField;
            final first = list.firstWhere(
              (e) => e is String && e.isNotEmpty,
              orElse: () => null,
            );
            if (first is String) imageUrl = first;
          }

          _products.add(Product(
            id: d.id,
            brand: data['brand'] as String? ?? '',
            name: data['name'] as String? ?? '',
            price: (data['price'] as num?)?.toDouble() ?? 0.0,
            currency: data['currency'] as String? ?? 'USD',
            category: data['category'] as String? ?? '',
            ingredients:
                (data['ingredients'] as List<dynamic>?)?.cast<String>() ??
                    <String>[],
            claims: (data['claims'] as List<dynamic>?)?.cast<String>() ??
                <String>[],
            ratingAvg: (data['ratingAvg'] as num?)?.toDouble() ?? 0.0,
            ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
            imageUrl: imageUrl,
            thumbnailUrl: data['thumbnailUrl'] as String?,
          ));
        } catch (e, st) {
          debugPrint('ProductsRepository: failed to parse product ${d.id}: $e');
          debugPrint(st.toString());
          // Skip invalid document but continue processing others
        }
      }
      notifyListeners();
    }, onError: (e) {
      // ignore errors for now
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<Product> all() => List.unmodifiable(_products);

  Future<void> add(Product p) async {
    await _fire.collection('products').doc(p.id).set({
      'brand': p.brand,
      'name': p.name,
      'price': p.price,
      'currency': p.currency,
      'category': p.category,
      'ingredients': p.ingredients,
      'claims': p.claims,
      'ratingAvg': p.ratingAvg,
      'ratingCount': p.ratingCount,
      'imageUrl': p.imageUrl,
    });
    // Optimistically update local cache so UI reflects the new product
    // immediately without waiting for the next Firestore snapshot.
    try {
      _products.add(p);
      notifyListeners();
    } catch (_) {}
  }

  /// Update only the imageUrl field for a product and update local cache.
  Future<void> updateImage(String id, String imageUrl,
      {String? thumbnailUrl}) async {
    try {
      debugPrint(
          'ProductsRepository: updating image for product $id -> $imageUrl');
      final update = {'imageUrl': imageUrl};
      if (thumbnailUrl != null) update['thumbnailUrl'] = thumbnailUrl;
      await _fire.collection('products').doc(id).update(update);
      final idx = _products.indexWhere((e) => e.id == id);
      if (idx != -1) {
        final old = _products[idx];
        final updated = Product(
          id: old.id,
          brand: old.brand,
          name: old.name,
          price: old.price,
          currency: old.currency,
          category: old.category,
          ingredients: old.ingredients,
          claims: old.claims,
          ratingAvg: old.ratingAvg,
          ratingCount: old.ratingCount,
          imageUrl: imageUrl,
          thumbnailUrl: thumbnailUrl ?? old.thumbnailUrl,
        );
        _products[idx] = updated;
        notifyListeners();
      }
      debugPrint('ProductsRepository: image update complete for product $id');
    } catch (e, st) {
      debugPrint('ProductsRepository: failed to update image for $id: $e');
      debugPrint(st.toString());
      rethrow;
    }
  }

  Future<void> remove(String id) async {
    await _fire.collection('products').doc(id).delete();
    // Update local cache immediately
    _products.removeWhere((e) => e.id == id);
    notifyListeners();
  }
}
