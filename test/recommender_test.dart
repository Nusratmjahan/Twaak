import 'package:flutter_test/flutter_test.dart';
import 'package:myskinapp/data/models/product.dart';
import 'package:myskinapp/data/models/skin_profile.dart';
import 'package:myskinapp/services/recommender_service.dart';

void main() {
  test('recommender prefers products matching concerns and budget', () {
    final products = [
      Product(
        id: 'a',
        brand: 'X',
        name: 'Niacinamide Serum',
        price: 1400, // within low band (<1500 BDT)
        currency: 'BDT',
        category: 'serum',
        ingredients: ['niacinamide'],
        claims: ['fragrance-free'],
        ratingAvg: 4.8,
        ratingCount: 100,
      ),
      Product(
        id: 'b',
        brand: 'Y',
        name: 'Basic Moisturizer',
        price: 3200, // high band (>3000 BDT)
        currency: 'BDT',
        category: 'moisturizer',
        ingredients: ['ceramide'],
        claims: [],
        ratingAvg: 4.0,
        ratingCount: 10,
      ),
    ];
    final profile = SkinProfile(
      type: SkinType.oily,
      concerns: ['acne', 'pores'],
      sensitivities: ['fragrance'],
      budgetBand: 'low',
    );
    final recs = RecommenderService().recommend(products: products, profile: profile);

    expect(recs.first.product.id, 'a'); // matches niacinamide + budget + fragrance-free
  });
}
