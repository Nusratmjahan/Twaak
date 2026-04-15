import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image_picker/image_picker.dart';

/// Cloudinary image upload helper for web/mobile.
///
/// Uses unsigned uploads via an upload preset.
class CloudinaryService {
  CloudinaryService()
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://api.cloudinary.com/v1_1/$cloudName',
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 120),
        ));

  static const String cloudName = 'dtzklqwaq';
  static const String uploadPreset = 'myskinapp';
  // Public ID prefix (PIED): we'll suffix with a timestamp to avoid overwrites.
  static const String defaultPublicIdPrefix =
      'e865029f-b3cd-4d90-b892-5eebfbbb730a';

  final Dio _dio;

  /// Upload a data: URL directly to Cloudinary.
  /// Returns the secure_url.
  Future<String> uploadDataUrl(
    String dataUrl, {
    String? folder,
    String? publicId,
    void Function(double pct)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    onStatus?.call('Starting');
    final pid = publicId ?? _uniquePublicId();
    final form = FormData.fromMap({
      'file': dataUrl,
      'upload_preset': uploadPreset,
      if (folder != null) 'folder': folder,
      'public_id': pid,
    });
    try {
      final resp = await _dio.post<Map<String, dynamic>>(
        '/image/upload',
        data: form,
        onSendProgress: (sent, total) {
          if (total > 0) onProgress?.call(sent / total);
          onStatus?.call('Uploading...');
        },
      );
      final url = resp.data?['secure_url'] as String?;
      if (resp.statusCode == 200 && url != null && url.isNotEmpty) {
        onStatus?.call('Done');
        return url;
      }
      throw Exception('Cloudinary upload failed (${resp.statusCode})');
    } catch (e) {
      debugPrint('Cloudinary uploadDataUrl failed: $e');
      rethrow;
    }
  }

  /// Upload raw bytes via multipart to Cloudinary.
  /// Returns the secure_url.
  Future<String> uploadBytes(
    Uint8List bytes, {
    String fileName = 'image.jpg',
    String? folder,
    String? publicId,
    void Function(double pct)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    onStatus?.call('Starting');
    // Sanitize public_id: Cloudinary only allows alphanumeric, hyphen, underscore
    var pid = publicId ?? _uniquePublicId();
    pid = pid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

    final file = MultipartFile.fromBytes(bytes, filename: fileName);
    final formData = <String, dynamic>{
      'file': file,
      'upload_preset': uploadPreset,
    };

    // Don't send folder or public_id - many unsigned presets don't allow them
    // The preset configuration on Cloudinary will handle organization

    final form = FormData.fromMap(formData);
    try {
      final resp = await _dio.post<Map<String, dynamic>>(
        '/image/upload',
        data: form,
        onSendProgress: (sent, total) {
          if (total > 0) onProgress?.call(sent / total);
          onStatus?.call('Uploading...');
        },
      );
      final url = resp.data?['secure_url'] as String?;
      if (resp.statusCode == 200 && url != null && url.isNotEmpty) {
        onStatus?.call('Done');
        return url;
      }
      throw Exception('Cloudinary upload failed (${resp.statusCode})');
    } on DioException catch (e) {
      debugPrint('Cloudinary uploadBytes failed: $e');
      debugPrint('Response data: ${e.response?.data}');
      debugPrint('Status code: ${e.response?.statusCode}');
      rethrow;
    } catch (e) {
      debugPrint('Cloudinary uploadBytes failed: $e');
      rethrow;
    }
  }

  /// Upload a picked file (XFile) to Cloudinary.
  Future<String> uploadXFile(
    XFile file, {
    String? folder,
    String? publicId,
    void Function(double pct)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    final bytes = await file.readAsBytes();
    final name = (file.name.isNotEmpty ? file.name : 'image.jpg');
    return uploadBytes(
      bytes,
      fileName: name,
      folder: folder,
      publicId: publicId,
      onProgress: onProgress,
      onStatus: onStatus,
    );
  }

  /// Upload a file and request derived transformations (eager).
  /// Returns the full response map from Cloudinary which may include 'secure_url' and 'eager' array.
  Future<Map<String, dynamic>> uploadXFileWithDerivatives(
    XFile file, {
    String? folder,
    String? publicId,
    List<String>? eagerTransforms,
    void Function(double pct)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    final bytes = await file.readAsBytes();
    final name = (file.name.isNotEmpty ? file.name : 'image.jpg');

    // Build form data similar to uploadBytes but include 'eager' if requested
    var pid = publicId ?? _uniquePublicId();
    pid = pid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

    final filePart = MultipartFile.fromBytes(bytes, filename: name);
    final formData = <String, dynamic>{
      'file': filePart,
      'upload_preset': uploadPreset,
    };
    if (folder != null && folder.isNotEmpty) formData['folder'] = folder;
    if (eagerTransforms != null && eagerTransforms.isNotEmpty) {
      // eager expects a '|' separated list
      formData['eager'] = eagerTransforms.join('|');
    }

    final form = FormData.fromMap(formData);
    try {
      final resp = await _dio.post<Map<String, dynamic>>(
        '/image/upload',
        data: form,
        onSendProgress: (sent, total) {
          if (total > 0) onProgress?.call(sent / total);
          onStatus?.call('Uploading...');
        },
      );
      final data = resp.data ?? <String, dynamic>{};
      if (resp.statusCode == 200) return data;
      throw Exception('Cloudinary upload failed (${resp.statusCode})');
    } on DioException catch (e) {
      debugPrint('Cloudinary uploadWithDerivatives failed: $e');
      debugPrint('Response data: ${e.response?.data}');
      rethrow;
    }
  }

  String _uniquePublicId() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    return '${defaultPublicIdPrefix}_$ms';
  }

  /// Build a Cloudinary delivery URL that requests a transformation such as fit/pad.
  /// Example: buildTransformUrl(baseUrl, width: 112, height: 112, crop: 'fit')
  String buildTransformUrl(String baseUrl,
      {int width = 112, int height = 112, String crop = 'fit'}) {
    try {
      if (baseUrl.contains('/upload/')) {
        final parts = baseUrl.split('/upload/');
        final before = parts[0];
        final after = parts.sublist(1).join('/upload/');
        final transform = 'w_$width,h_$height,c_$crop,q_auto,f_auto';
        return '$before/upload/$transform/$after';
      }
    } catch (_) {}
    return baseUrl;
  }
}
