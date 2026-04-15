// DEPRECATED: This Firebase Storage-based service is obsolete and retained
// only as a compile-time stub. All uploads now use Cloudinary via
// `CloudinaryService`.
// Do not use this class; any invocation will throw at runtime.

import 'package:image_picker/image_picker.dart';

/// Deprecated stub maintained to avoid import errors while migrating.
class StorageService {
  StorageService();

  /// Journal photo uploads are no longer supported via Firebase Storage.
  /// Use CloudinaryService instead.
  Future<String> uploadJournalPhoto({
    required String uid,
    required String dateIso,
    required XFile file,
    void Function(double)? onProgress,
    void Function(String)? onStatus,
  }) async =>
      throw UnsupportedError(
        'StorageService is deprecated. Use CloudinaryService instead.',
      );

  /// Product image uploads are no longer supported via Firebase Storage.
  /// Use CloudinaryService instead.
  Future<String> uploadProductImage({
    required String productId,
    required XFile file,
    void Function(double)? onProgress,
    void Function(String)? onStatus,
  }) async =>
      throw UnsupportedError(
        'StorageService is deprecated. Use CloudinaryService instead.',
      );
}
