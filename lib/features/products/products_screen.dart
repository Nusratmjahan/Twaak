import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:myskinapp/core/app_scaffold.dart';
import 'package:myskinapp/core/constants/budget.dart';
import 'package:myskinapp/core/theme.dart';
import 'package:myskinapp/data/models/product.dart';
import 'package:myskinapp/providers.dart';
import 'package:myskinapp/services/recommender_service.dart';
import 'package:myskinapp/services/cloudinary_service.dart';

enum BudgetTier { low, mid, high }

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  final TextEditingController _searchCtl = TextEditingController();
  String _query = '';
  Timer? _debounce;
  BudgetTier? _budget; // null = none selected
  String _skinType = 'All Type';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      setState(() => _query = value.trim());
    });
  }

  void _clearAll() {
    setState(() {
      _query = '';
      _searchCtl.text = '';
      _budget = null;
      _skinType = 'All Type';
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(productsRepoProvider);
    final profile = ref.watch(skinProfileProvider);
    final tokens = Theme.of(context).extension<AppTokens>();
    final products = repo.all();
    List<Product> list = products;
    List<Recommendation> recs = [];
    if (profile != null) {
      recs = ref
          .read(recommenderProvider)
          .recommend(products: products, profile: profile);
      list = recs.map((r) => r.product).toList();
    }

    // Apply search and filters (AND logic)
    list = list.where((p) {
      // Search by brand or name
      final q = _query.toLowerCase();
      final matchesQuery = q.isEmpty ||
          p.brand.toLowerCase().contains(q) ||
          p.name.toLowerCase().contains(q);

      // Budget filter
      bool matchesBudget = true;
      if (_budget != null) {
        switch (_budget!) {
          case BudgetTier.low:
            matchesBudget = Budget.isLow(p.price, p.currency);
            break;
          case BudgetTier.mid:
            matchesBudget = Budget.isMid(p.price, p.currency);
            break;
          case BudgetTier.high:
            matchesBudget = Budget.isHigh(p.price, p.currency);
            break;
        }
      }

      // Skin type filter (default All Type = no filter)
      bool matchesSkin = true;
      if (_skinType != 'All Type') {
        final t = _skinType.toLowerCase();
        // Use claims or ingredients as a proxy until explicit field exists
        final hay = [...p.claims, ...p.ingredients]
            .map((e) => e.toLowerCase())
            .toList();
        matchesSkin = hay.any((e) => e.contains(t));
      }

      return matchesQuery && matchesBudget && matchesSkin;
    }).toList();

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.all(tokens?.space.md ?? 12),
          child: TextField(
            onChanged: _onQueryChanged,
            controller: _searchCtl,
            decoration: InputDecoration(
              hintText: 'Search by brand or name…',
              prefixIcon: Icon(Icons.search, color: Colors.purple[700]),
              filled: true,
              fillColor: Colors.purple.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.purple.withOpacity(0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.purple.withOpacity(0.3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.purple[700]!, width: 2),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens?.space.md ?? 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                label: const Text('Low < ৳1000'),
                selected: _budget == BudgetTier.low,
                onSelected: (v) =>
                    setState(() => _budget = v ? BudgetTier.low : null),
                selectedColor: Colors.green[100],
                checkmarkColor: Colors.green[700],
                side: BorderSide(
                  color: _budget == BudgetTier.low
                      ? Colors.green[700]!
                      : Colors.grey[300]!,
                ),
              ),
              FilterChip(
                label: const Text('Mid ৳1000–৳1500'),
                selected: _budget == BudgetTier.mid,
                onSelected: (v) =>
                    setState(() => _budget = v ? BudgetTier.mid : null),
                selectedColor: Colors.amber[100],
                checkmarkColor: Colors.amber[900],
                side: BorderSide(
                  color: _budget == BudgetTier.mid
                      ? Colors.amber[900]!
                      : Colors.grey[300]!,
                ),
              ),
              FilterChip(
                label: const Text('High > ৳1500'),
                selected: _budget == BudgetTier.high,
                onSelected: (v) =>
                    setState(() => _budget = v ? BudgetTier.high : null),
                selectedColor: Colors.purple[100],
                checkmarkColor: Colors.purple[700],
                side: BorderSide(
                  color: _budget == BudgetTier.high
                      ? Colors.purple[700]!
                      : Colors.grey[300]!,
                ),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('All Type'),
                selected: _skinType == 'All Type',
                onSelected: (_) => setState(() => _skinType = 'All Type'),
                selectedColor: Colors.blue[100],
                labelStyle: TextStyle(
                  color: _skinType == 'All Type'
                      ? Colors.blue[900]
                      : Colors.grey[700],
                  fontWeight: _skinType == 'All Type'
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
                side: BorderSide(
                  color: _skinType == 'All Type'
                      ? Colors.blue[700]!
                      : Colors.grey[300]!,
                ),
              ),
              ChoiceChip(
                label: const Text('Oily'),
                selected: _skinType == 'Oily',
                onSelected: (_) => setState(() => _skinType = 'Oily'),
                selectedColor: Colors.orange[100],
                labelStyle: TextStyle(
                  color: _skinType == 'Oily'
                      ? Colors.orange[900]
                      : Colors.grey[700],
                  fontWeight:
                      _skinType == 'Oily' ? FontWeight.bold : FontWeight.normal,
                ),
                side: BorderSide(
                  color: _skinType == 'Oily'
                      ? Colors.orange[700]!
                      : Colors.grey[300]!,
                ),
              ),
              ChoiceChip(
                label: const Text('Dry'),
                selected: _skinType == 'Dry',
                onSelected: (_) => setState(() => _skinType = 'Dry'),
                selectedColor: Colors.teal[100],
                labelStyle: TextStyle(
                  color:
                      _skinType == 'Dry' ? Colors.teal[900] : Colors.grey[700],
                  fontWeight:
                      _skinType == 'Dry' ? FontWeight.bold : FontWeight.normal,
                ),
                side: BorderSide(
                  color: _skinType == 'Dry'
                      ? Colors.teal[700]!
                      : Colors.grey[300]!,
                ),
              ),
              ChoiceChip(
                label: const Text('Combination'),
                selected: _skinType == 'Combination',
                onSelected: (_) => setState(() => _skinType = 'Combination'),
                selectedColor: Colors.indigo[100],
                labelStyle: TextStyle(
                  color: _skinType == 'Combination'
                      ? Colors.indigo[900]
                      : Colors.grey[700],
                  fontWeight: _skinType == 'Combination'
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
                side: BorderSide(
                  color: _skinType == 'Combination'
                      ? Colors.indigo[700]!
                      : Colors.grey[300]!,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: _clearAll,
                icon: const Icon(Icons.clear_all),
                label: const Text('Clear all'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.purple[700],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    Widget listView;
    if (list.isEmpty) {
      final roleAsync = ref.read(currentUserRoleProvider);
      final role = roleAsync.when(
        data: (r) => r,
        loading: () => null,
        error: (_, __) => null,
      );
      listView = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('No products match your filters',
                  style: TextStyle(fontSize: 18)),
              const SizedBox(height: 8),
              const Text('Try clearing filters or search.'),
              const SizedBox(height: 12),
              if (role == 'admin')
                FilledButton(
                  onPressed: () {
                    try {
                      context.push('/admin/products');
                    } catch (_) {}
                  },
                  child: const Text('Open Admin Products'),
                )
              else
                OutlinedButton(
                  onPressed: () {
                    ref.invalidate(productsRepoProvider);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Refreshing products...')),
                    );
                  },
                  child: const Text('Refresh'),
                ),
            ],
          ),
        ),
      );
    } else {
      listView = CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: header),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final p = list[i];
                final reasons = recs
                    .where((r) => r.product.id == p.id)
                    .map((r) => r.reasons)
                    .expand((e) => e)
                    .toList();
                return Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: tokens?.space.md ?? 12,
                      vertical: (tokens?.space.sm ?? 8) / 2),
                  child: Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: Colors.purple.withOpacity(0.1),
                        width: 1,
                      ),
                    ),
                    child: InkWell(
                      onTap: () => context.push('/products/${p.id}'),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Product image with gradient border
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.purple[700]!,
                                    Colors.blue[400]!,
                                  ],
                                ),
                              ),
                              padding: const EdgeInsets.all(2),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  color: Colors.white,
                                  child: (p.thumbnailUrl ?? p.imageUrl) != null
                                      ? Image.network(
                                          p.thumbnailUrl ??
                                              CloudinaryService()
                                                  .buildTransformUrl(
                                                      p.imageUrl!,
                                                      width: 128,
                                                      height: 128,
                                                      crop: 'fit'),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => Icon(
                                              Icons.broken_image,
                                              color: Colors.grey[400]),
                                        )
                                      : Icon(Icons.image_not_supported,
                                          color: Colors.grey[400]),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Product details
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${p.brand} — ${p.name}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.purple[50],
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '৳${p.price.toStringAsFixed(0)}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.purple[700],
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        p.category,
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(Icons.star,
                                          size: 14, color: Colors.amber[700]),
                                      const SizedBox(width: 2),
                                      Text(
                                        p.ratingAvg.toStringAsFixed(1),
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (reasons.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: reasons.take(3).map((r) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.blue[100]!,
                                                Colors.purple[100]!,
                                              ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            r,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.purple[900],
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            // Arrow indicator
                            Icon(Icons.chevron_right,
                                color: Colors.purple[300]),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
              childCount: list.length,
            ),
          ),
        ],
      );
    }

    return AppScaffold(title: 'Products', body: listView);
  }
}
