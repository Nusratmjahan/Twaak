class Product {
  Product({
    required this.id,
    required this.brand,
    required this.name,
    required this.price,
    required this.currency,
    required this.category,
    required this.ingredients,
    required this.claims,
    required this.ratingAvg,
    required this.ratingCount,
    this.imageUrl,
    this.thumbnailUrl,
    this.images,
    this.ai,
    this.relatedProductIds,
    this.skinTypes,
  });

  final String id;
  final String brand;
  final String name;
  final double price;
  final String currency;
  final String category;
  final List<String> ingredients;
  final List<String> claims;
  final double ratingAvg;
  final int ratingCount;
  final String? imageUrl;
  final String? thumbnailUrl;
  final List<String>? images;
  final ProductAI? ai;
  final List<String>? relatedProductIds;
  final List<String>? skinTypes;
}

class ProductAI {
  ProductAI({
    required this.headline,
    required this.why,
    this.routine,
    this.tips,
    this.homeRemedies,
    this.consultAdvice,
  });

  final String headline;
  final List<String> why;
  final ProductRoutine? routine;
  final List<String>? tips;
  final List<HomeRemedy>? homeRemedies;
  final ConsultAdvice? consultAdvice;
}

class ProductRoutine {
  ProductRoutine({
    required this.am,
    required this.pm,
  });

  final List<RoutineStep> am;
  final List<RoutineStep> pm;
}

class RoutineStep {
  RoutineStep({
    required this.step,
    this.productId,
    this.ingredient,
    this.priceTier,
    this.howToUse,
  });

  final String step;
  final String? productId;
  final String? ingredient;
  final String? priceTier;
  final String? howToUse;
}

class HomeRemedy {
  HomeRemedy({
    required this.remedy,
    required this.howToUse,
    this.benefits,
    this.caution,
  });

  final String remedy;
  final String howToUse;
  final List<String>? benefits;
  final String? caution;
}

class ConsultAdvice {
  ConsultAdvice({
    required this.severity,
    required this.message,
    this.actionText,
  });

  final String severity; // 'low', 'moderate', 'severe'
  final String message;
  final String? actionText;
}
