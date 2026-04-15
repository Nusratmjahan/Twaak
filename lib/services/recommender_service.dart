import 'package:myskinapp/data/models/product.dart';
import 'package:myskinapp/data/models/skin_profile.dart';

class Recommendation {
  Recommendation({
    required this.product,
    required this.score,
    required this.reasons,
  });

  final Product product;
  final double score;
  final List<String> reasons;
}

class RecommenderService {
  List<Recommendation> recommend({
    required List<Product> products,
    required SkinProfile profile,
  }) {
    final List<Recommendation> recs = [];

    // Very simple mapping from concerns -> beneficial ingredients
    final concernToIngredient = <String, List<String>>{
      'acne': ['niacinamide', 'salicylic acid', 'azelaic acid', 'zinc'],
      'pores': ['niacinamide'],
      'redness': ['azelaic acid', 'ceramide'],
      'hyperpigmentation': ['ascorbic acid', 'vitamin c'],
      'dryness': ['hyaluronic acid', 'ceramide', 'squalane'],
      'oiliness': ['niacinamide', 'zinc'],
    };

    final sensitivities = profile.sensitivities.map((s) => s.toLowerCase()).toSet();

    // Rough price bands for budget matching (converted to BDT)
    final priceBands = <String, (double, double)>{
      'low': (0, 1500.0),
      'mid': (1500.0, 3000.0),
      'high': (3000.0, 1000000.0),
    };
    final band = priceBands[profile.budgetBand] ?? priceBands['mid']!;

    for (final p in products) {
      double score = 0;
      final reasons = <String>[];

      // +3 per concern that matches product ingredients
      for (final c in profile.concerns) {
        final beneficial = concernToIngredient[c.toLowerCase()] ?? const [];
        final hasBeneficial = p.ingredients.any(
              (ing) => beneficial.contains(ing.toLowerCase()),
        );
        if (hasBeneficial) {
          score += 3;
          reasons.add('good for $c');
        }
      }

      // Sensitivity: fragrance
      final isFragranceFree = p.claims.map((e) => e.toLowerCase()).contains('fragrance-free');
      if (sensitivities.contains('fragrance')) {
        if (isFragranceFree) {
          reasons.add('fragrance-free');
        } else {
          score -= 5;
          reasons.add('may contain fragrance');
        }
      }

      // +1 if price within selected budget band
      if (p.price >= band.$1 && p.price < band.$2) {
        score += 1;
        reasons.add('within budget');
      }

      // Add rating weight (normalize 0..1 -> +0..1.5)
      score += (p.ratingAvg / 5.0) * 1.5;

      // Skip completely neutral items
      if (reasons.isEmpty && score == 0) continue;

      recs.add(
        Recommendation(product: p, score: score, reasons: reasons),
      );
    }

    recs.sort((a, b) => b.score.compareTo(a.score));
    return recs.take(10).toList();
  }
}
