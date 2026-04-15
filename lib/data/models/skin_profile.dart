enum SkinType { dry, normal, combination, oily, sensitive }

class SkinProfile {
  SkinProfile({
    required this.type,
    required this.concerns,
    required this.sensitivities,
    required this.budgetBand,
  });

  final SkinType type;
  final List<String> concerns; // e.g. ['acne', 'pores']
  final List<String> sensitivities; // e.g. ['fragrance']
  final String budgetBand; // 'low' | 'mid' | 'high'
}
