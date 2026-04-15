class Review {
  Review(
      {required this.productId,
      required this.author,
      required this.text,
      this.rating = 0});
  final String productId;
  final String author;
  final String text;
  final int rating; // 0..5
}

class ReviewsRepository {
  final Map<String, List<Review>> _byProduct = {};

  List<Review> forProduct(String productId) =>
      List.unmodifiable(_byProduct[productId] ?? []);

  void add(Review r) {
    _byProduct.putIfAbsent(r.productId, () => []).add(r);
  }

  // Simple average rating
  double average(String productId) {
    final list = _byProduct[productId];
    if (list == null || list.isEmpty) return 0.0;
    final sum = list.fold<int>(0, (p, e) => p + e.rating);
    return sum / list.length;
  }
}
