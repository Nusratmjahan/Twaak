import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:myskinapp/data/models/skin_profile.dart';
import 'package:myskinapp/providers.dart';

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  SkinType? _type = SkinType.normal;
  final _concerns = <String>{};
  final _sensitivities = <String>{};
  String _budget = 'mid';

  void _toggle(Set<String> set, String value) {
    if (set.contains(value)) {
      set.remove(value);
    } else {
      set.add(value);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final chips = (List<String> values, Set<String> set) => Wrap(
          spacing: 8,
          runSpacing: -4,
          children: values.map((v) {
            final selected = set.contains(v);
            return FilterChip(
              label: Text(v),
              selected: selected,
              onSelected: (_) => _toggle(set, v),
            );
          }).toList(),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Skin Quiz')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('1) What is your skin type?',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButton<SkinType>(
            value: _type,
            items: SkinType.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                .toList(),
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 16),
          const Text('2) Main concerns',
              style: TextStyle(fontWeight: FontWeight.bold)),
          chips([
            'acne',
            'pores',
            'redness',
            'hyperpigmentation',
            'dryness',
            'oiliness'
          ], _concerns),
          const SizedBox(height: 16),
          const Text('3) Sensitivities',
              style: TextStyle(fontWeight: FontWeight.bold)),
          chips(['fragrance', 'alcohol'], _sensitivities),
          const SizedBox(height: 16),
          const Text('4) Budget',
              style: TextStyle(fontWeight: FontWeight.bold)),
          DropdownButton<String>(
            value: _budget,
            items: const [
              DropdownMenuItem(value: 'low', child: Text('Low')),
              DropdownMenuItem(value: 'mid', child: Text('Mid')),
              DropdownMenuItem(value: 'high', child: Text('High')),
            ],
            onChanged: (v) => setState(() => _budget = v ?? 'mid'),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('See Recommendations'),
            onPressed: () {
              final profile = SkinProfile(
                type: _type ?? SkinType.normal,
                concerns: _concerns.toList(),
                sensitivities: _sensitivities.toList(),
                budgetBand: _budget,
              );
              // Save profile
              ref.read(skinProfileProvider.notifier).state = profile;

              // Generate recommendations and add to journal
              final products = ref.read(productsRepoProvider).all();
              final recs = ref
                  .read(recommenderProvider)
                  .recommend(products: products, profile: profile);
              final topIds = recs.map((r) => r.product.id).take(3).toList();
              ref.read(journalRepoProvider).addRecommendation(
                  title: 'Recommendation', productIds: topIds);

              // Navigate to product list
              context.go('/products');
            },
          )
        ],
      ),
    );
  }
}
