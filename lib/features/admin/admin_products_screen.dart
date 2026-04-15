import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:myskinapp/data/models/product.dart';
import 'package:myskinapp/providers.dart';
import 'package:myskinapp/services/cloudinary_service.dart';

class AdminProductsScreen extends ConsumerStatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  ConsumerState<AdminProductsScreen> createState() =>
      _AdminProductsScreenState();
}

class _AdminProductsScreenState extends ConsumerState<AdminProductsScreen> {
  // Firestore usage done inline where needed.
  final _picker = ImagePicker();
  final _brand = TextEditingController();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _currency = TextEditingController(text: 'BDT');
  final _category = TextEditingController();
  final _ingredients = TextEditingController();
  final _claims = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _brand.dispose();
    _name.dispose();
    _price.dispose();
    _currency.dispose();
    _category.dispose();
    _ingredients.dispose();
    _claims.dispose();
    super.dispose();
  }

  Future<void> _addProduct() async {
    final brand = _brand.text.trim();
    final name = _name.text.trim();
    if (brand.isEmpty || name.isEmpty) return;
    setState(() => _loading = true);
    final id =
        '${brand.toLowerCase().replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}';
    final price = double.tryParse(_price.text) ?? 0.0;
    // Build product without image first and add immediately so UI is fast.
    final productForRepo = Product(
      id: id,
      brand: brand,
      name: name,
      price: price,
      currency: _currency.text.trim().isEmpty ? 'BDT' : _currency.text.trim(),
      category: _category.text.trim(),
      ingredients: _ingredients.text.trim().isEmpty
          ? <String>[]
          : _ingredients.text.split(',').map((s) => s.trim()).toList(),
      claims: _claims.text.trim().isEmpty
          ? <String>[]
          : _claims.text.split(',').map((s) => s.trim()).toList(),
      ratingAvg: 0.0,
      ratingCount: 0,
      imageUrl: null,
    );

    final repo = ref.read(productsRepoProvider);
    try {
      await repo.add(productForRepo);

      // clear inputs right away
      _brand.clear();
      _name.clear();
      _price.clear();
      _category.clear();
      _ingredients.clear();
      _claims.clear();

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Product added')));
      }

      // Pick image AFTER creating the product so upload can run in background
      final pick = await _picker.pickImage(source: ImageSource.gallery);
      if (pick != null) {
        // Notify user the background upload is starting.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Uploading product image...')));
        }

        // upload in background; don't block the UI. If it fails, notify user.
        // ignore: unawaited_futures
        Future(() async {
          try {
            debugPrint('Admin: starting image upload for product $id');
            final cloudinary = CloudinaryService();
            // Simple upload without folder or any extra params to avoid 400 errors
            final imageUrl = await cloudinary.uploadXFile(
              pick,
              onProgress: (p) {
                debugPrint(
                    'Admin: upload progress for $id -> ${p.toStringAsFixed(2)}');
              },
              onStatus: (s) {
                debugPrint('Admin: upload status for $id -> $s');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Upload: $s'),
                        duration: const Duration(seconds: 1)),
                  );
                }
              },
            );

            // Generate thumbnail URL using transformation
            String? thumb;
            if (imageUrl.isNotEmpty) {
              thumb = cloudinary.buildTransformUrl(
                imageUrl,
                width: 112,
                height: 112,
                crop: 'fit',
              );
            }

            debugPrint(
                'Admin: image upload finished for product $id -> $imageUrl (thumb: $thumb)');
            if (imageUrl.isNotEmpty) {
              await repo.updateImage(id, imageUrl, thumbnailUrl: thumb);
            }
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Product image uploaded')));
            }
          } catch (e, st) {
            debugPrint('Admin: image upload failed for product $id: $e');
            debugPrint(st.toString());
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(
                      'Image upload failed for product: ${e.toString()}')));
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to add product: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _removeProduct(String id) async {
    try {
      final repo = ref.read(productsRepoProvider);
      await repo.remove(id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Product removed')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to remove product: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(productsRepoProvider);
    final products = repo.all();
    return Scaffold(
      appBar: AppBar(title: const Text('Admin — Products')),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Expanded(
              child: ListView.separated(
                itemCount: products.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final p = products[i];
                  return Card(
                    child: ListTile(
                      leading: (p.thumbnailUrl ?? p.imageUrl) != null
                          ? SizedBox(
                              width: 56,
                              height: 56,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  color: Colors.grey[100],
                                  alignment: Alignment.center,
                                  child: Image.network(
                                    p.thumbnailUrl ??
                                        CloudinaryService().buildTransformUrl(
                                            p.imageUrl!,
                                            width: 112,
                                            height: 112,
                                            crop: 'fit'),
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(Icons.broken_image),
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox(width: 56, height: 56),
                      title: Text('${p.brand} — ${p.name}'),
                      subtitle: Text(
                          '${p.category} • ৳${p.price.toStringAsFixed(0)}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_forever),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Remove product?'),
                              content: const Text(
                                  'This will remove the product for all users.'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel')),
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Remove')),
                              ],
                            ),
                          );
                          if (ok == true) await _removeProduct(p.id);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(),
            // Make the form scrollable and spaced to avoid overlap on small screens
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                        controller: _brand,
                        decoration: const InputDecoration(labelText: 'Brand')),
                    const SizedBox(height: 8),
                    TextField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Name')),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: TextField(
                              keyboardType: TextInputType.number,
                              controller: _price,
                              decoration:
                                  const InputDecoration(labelText: 'Price'))),
                      const SizedBox(width: 8),
                      SizedBox(
                          width: 120,
                          child: TextField(
                              controller: _currency,
                              decoration:
                                  const InputDecoration(labelText: 'Currency')))
                    ]),
                    const SizedBox(height: 8),
                    TextField(
                        controller: _category,
                        decoration:
                            const InputDecoration(labelText: 'Category')),
                    const SizedBox(height: 8),
                    TextField(
                        controller: _ingredients,
                        decoration: const InputDecoration(
                            labelText: 'Ingredients (comma separated)')),
                    const SizedBox(height: 8),
                    TextField(
                        controller: _claims,
                        decoration: const InputDecoration(
                            labelText: 'Claims (comma separated)')),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                        onPressed: _loading ? null : _addProduct,
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.add),
                        label: _loading
                            ? const Text('Adding...')
                            : const Text('Add product')),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
