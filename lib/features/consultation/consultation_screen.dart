import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// Replaced Firebase Storage with Cloudinary for image uploads
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:myskinapp/services/cloudinary_service.dart';
import 'package:myskinapp/providers.dart';
import 'package:myskinapp/data/models/product.dart';

class ConsultationScreen extends StatefulWidget {
  const ConsultationScreen({super.key});

  @override
  State<ConsultationScreen> createState() => _ConsultationScreenState();
}

class _ConsultationScreenState extends State<ConsultationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _concern = TextEditingController();
  final _notes = TextEditingController();
  String _preferredTime = 'Anytime';
  bool _isSubmitting = false;

  final List<String> _notesImages = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Consultation')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.teal.shade50, Colors.cyan.shade50],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.teal.shade200, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.teal.shade100,
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.medical_services,
                          color: Colors.teal.shade700, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        'New Consultation Request',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.teal.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Form(
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _concern,
                          decoration:
                              const InputDecoration(labelText: 'Main concern'),
                          validator: (v) =>
                              (v == null || v.isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _preferredTime,
                          items: const [
                            DropdownMenuItem(
                                value: 'Anytime', child: Text('Anytime')),
                            DropdownMenuItem(
                                value: 'Morning', child: Text('Morning')),
                            DropdownMenuItem(
                                value: 'Afternoon', child: Text('Afternoon')),
                            DropdownMenuItem(
                                value: 'Evening', child: Text('Evening')),
                          ],
                          onChanged: (v) =>
                              setState(() => _preferredTime = v ?? 'Anytime'),
                          decoration: const InputDecoration(
                              labelText: 'Preferred time'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _notes,
                          decoration: const InputDecoration(
                              labelText: 'Notes (optional)'),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: _pickFromGallery,
                              icon: const Icon(Icons.photo_library),
                              label: const Text('Pick from Gallery'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_notesImages.isNotEmpty)
                          SizedBox(
                            height: 80,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _notesImages.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, i) {
                                final url = _notesImages[i];
                                final Widget img = (url.startsWith('http') ||
                                        url.startsWith('data:') ||
                                        url.startsWith('blob:'))
                                    ? Image.network(
                                        url,
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 80,
                                          height: 80,
                                          color: Colors.grey,
                                          child: const Icon(Icons.broken_image),
                                        ),
                                      )
                                    : Container(
                                        width: 80,
                                        height: 80,
                                        color: Colors.grey,
                                        child: const Icon(Icons.broken_image));
                                return GestureDetector(
                                  onTap: () => _openImage(context, url),
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: img),
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 16),
                        Consumer(builder: (context, ref, _) {
                          return FilledButton(
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    final valid =
                                        _formKey.currentState?.validate() ??
                                            false;
                                    if (!valid) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'Please fill required fields')));
                                      debugPrint(
                                          'Consultation submit blocked: validation failed');
                                      return;
                                    }
                                    setState(() => _isSubmitting = true);
                                    final auth = FirebaseAuth.instance;
                                    final user = auth.currentUser;
                                    if (user == null) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'Please sign in to submit')));
                                      debugPrint(
                                          'Consultation submit blocked: user not signed in');
                                      setState(() => _isSubmitting = false);
                                      return;
                                    }
                                    final uid = user.uid;
                                    final email = user.email;
                                    debugPrint(
                                        'Consultation submit pressed by uid=$uid email=$email photos=${_notesImages.length}');

                                    try {
                                      // Fast path: create doc immediately
                                      final fire = FirebaseFirestore.instance;
                                      final imagesToProcess =
                                          List<String>.from(_notesImages);
                                      // Build owners array for a single-stream query (uid + optional email)
                                      final owners = <String>[
                                        uid,
                                        if (email != null) email
                                      ];
                                      final createdRef = await fire
                                          .collection('consultations')
                                          .add({
                                        'uid': uid,
                                        'email': email,
                                        'owners': owners,
                                        'concern': _concern.text,
                                        'preferredTime': _preferredTime,
                                        'notes': _notes.text,
                                        'photos': <String>[],
                                        'photosPending': imagesToProcess.length,
                                        'status': 'open',
                                        'createdAt':
                                            FieldValue.serverTimestamp(),
                                      });
                                      debugPrint(
                                          'Consultation created: ${createdRef.id}');

                                      // Background photo upload and update
                                      if (imagesToProcess.isNotEmpty) {
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(const SnackBar(
                                                content: Text(
                                                    'Uploading photos in background...')));
                                        unawaited(Future(() async {
                                          try {
                                            var appended = 0;
                                            for (var i = 0;
                                                i < imagesToProcess.length;
                                                i++) {
                                              final p = imagesToProcess[i];
                                              String? finalUrl;
                                              if (p.startsWith('data:')) {
                                                // Upload data URL directly to Cloudinary
                                                final cloud =
                                                    CloudinaryService();
                                                finalUrl =
                                                    await cloud.uploadDataUrl(
                                                  p,
                                                  folder: 'consultations/$uid',
                                                );
                                              } else if (p.startsWith('http')) {
                                                // If it's a remote http(s) link, just store it
                                                finalUrl = p;
                                              } else if (p
                                                  .startsWith('blob:')) {
                                                // blob: URLs are not stable/persistable; skip and notify
                                                debugPrint(
                                                    'Skipping blob: URL (unsupported for Firestore persistence) at index $i');
                                              } else {
                                                debugPrint(
                                                    'Unsupported photo format: $p');
                                              }

                                              if (finalUrl != null &&
                                                  finalUrl.isNotEmpty) {
                                                try {
                                                  await createdRef.update({
                                                    'photos':
                                                        FieldValue.arrayUnion(
                                                            [finalUrl]),
                                                  });
                                                  appended++;
                                                } catch (e) {
                                                  debugPrint(
                                                      'Failed to append photo URL: $e');
                                                }
                                              }
                                              // Always decrement pending once per processed item, even if skipped/failed
                                              try {
                                                await createdRef.update({
                                                  'photosPending':
                                                      FieldValue.increment(-1),
                                                });
                                              } catch (e) {
                                                debugPrint(
                                                    'Failed to decrement photosPending: $e');
                                              }
                                            }
                                            debugPrint(
                                                'Consultation ${createdRef.id} appended $appended/${imagesToProcess.length} photos');
                                            if (appended <
                                                imagesToProcess.length) {
                                              debugPrint(
                                                  'Some photos were not appended (unsupported format or error).');
                                            }
                                            // Ensure counter does not get stuck above 0
                                            try {
                                              await createdRef
                                                  .update({'photosPending': 0});
                                            } catch (_) {}
                                          } catch (e, st) {
                                            debugPrint(
                                                'Background upload failed for ${createdRef.id}: $e\n$st');
                                            try {
                                              await createdRef.update(
                                                  {'uploadError': true});
                                            } catch (_) {}
                                          }
                                        }));
                                      }

                                      // Clear form immediately
                                      setState(() {
                                        _concern.clear();
                                        _notes.clear();
                                        _preferredTime = 'Anytime';
                                        _notesImages.clear();
                                      });
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content:
                                                  Text('Request submitted')));
                                    } catch (e, st) {
                                      debugPrint(
                                          'Consultation submit failed: $e\n$st');
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(SnackBar(
                                                content: Text(
                                                    'Submit failed: ${e.toString()}')));
                                      }
                                    } finally {
                                      if (mounted)
                                        setState(() => _isSubmitting = false);
                                    }
                                  },
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Text('Submit request'),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.indigo.shade400, Colors.purple.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.history, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Past Consultation Requests',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, authSnap) {
              final user = authSnap.data;
              if (user == null)
                return const Center(
                    child: Text('Please sign in to see past requests'));
              final uid = user.uid;
              final email = user.email;

              final owners = <String>[uid, if (email != null) email];
              final stream = FirebaseFirestore.instance
                  .collection('consultations')
                  .where('owners', arrayContainsAny: owners)
                  .snapshots();

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text('Failed to load requests: ${snap.error}'),
                    );
                  }
                  final docs = (snap.data?.docs ??
                      <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                    ..sort((x, y) {
                      final aTs = x.data()['createdAt'] as Timestamp?;
                      final bTs = y.data()['createdAt'] as Timestamp?;
                      final aMs = aTs?.millisecondsSinceEpoch ?? 0;
                      final bMs = bTs?.millisecondsSinceEpoch ?? 0;
                      return bMs.compareTo(aMs);
                    });
                  if (docs.isEmpty) {
                    return const Center(child: Text('No requests yet'));
                  }

                  return Column(
                    children: docs.map((doc) {
                      final data = doc.data();
                      final photos =
                          (data['photos'] as List<dynamic>?)?.cast<String>() ??
                              <String>[];
                      final concern = data['concern'] as String? ?? '';
                      final preferred = data['preferredTime'] as String? ?? '';
                      final notes = data['notes'] as String? ?? '';
                      final report = data['report'] as String?;
                      final referredIds =
                          (data['referredProductIds'] as List<dynamic>?)
                                  ?.cast<String>() ??
                              const <String>[];
                      final pending =
                          (data['photosPending'] as num?)?.toInt() ?? 0;
                      return Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.blue.shade400,
                                    Colors.cyan.shade400
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  topRight: Radius.circular(12),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.chat_bubble,
                                      color: Colors.white, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      concern,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.white, size: 20),
                                    tooltip: 'Delete request',
                                    onPressed: () => _deleteConsultation(
                                        context, doc.id, concern),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.amber.shade300),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.schedule,
                                            color: Colors.amber.shade700,
                                            size: 16),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Preferred: $preferred',
                                          style: TextStyle(
                                              color: Colors.amber.shade900,
                                              fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (notes.trim().isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.blue.shade200),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.note,
                                                  color: Colors.blue.shade700,
                                                  size: 16),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Your Notes',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.blue.shade700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(notes,
                                              style: TextStyle(fontSize: 13)),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (pending > 0) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.orange.shade300),
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.orange.shade700,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Uploading photos... $pending remaining',
                                            style: TextStyle(
                                              color: Colors.orange.shade900,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (photos.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      height: 80,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: photos.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(width: 8),
                                        itemBuilder: (context, i) {
                                          final url = photos[i];
                                          final img = Image.network(
                                            url,
                                            width: 80,
                                            height: 80,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Container(
                                              width: 80,
                                              height: 80,
                                              color: Colors.grey,
                                              child: const Icon(
                                                  Icons.broken_image),
                                            ),
                                          );
                                          return GestureDetector(
                                            onTap: () =>
                                                _openImage(context, url),
                                            child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                child: img),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                  if (report != null &&
                                      report.trim().isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.green.shade50,
                                            Colors.teal.shade50
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: Colors.green.shade300,
                                            width: 2),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.green.shade100,
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.medical_information,
                                                  color: Colors.green.shade700,
                                                  size: 22),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Doctor Report',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                  color: Colors.green.shade700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              report,
                                              style: TextStyle(
                                                fontSize: 14,
                                                height: 1.5,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (referredIds.isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.purple.shade50,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: Colors.purple.shade200,
                                            width: 1.5),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.shopping_bag,
                                                  color: Colors.purple.shade700,
                                                  size: 20),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Referred Products',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: Colors.purple.shade700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          _ReferredProductsList(
                                              productIds: referredIds),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  // Removed _showAddPhotoDialog to enforce gallery-only photo addition on Consultation page.

  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final XFile? file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file != null) {
      try {
        final bytes = await file.readAsBytes();
        final base64Data = base64Encode(bytes);
        final mime = file.mimeType ?? 'image/png';
        final dataUrl = 'data:$mime;base64,$base64Data';
        setState(() => _notesImages.add(dataUrl));
      } catch (_) {
        // Ignore on web if we cannot read as bytes
      }
    }
  }

  void _openImage(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          child:
              InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
        );
      },
    );
  }

  Future<void> _deleteConsultation(
      BuildContext context, String docId, String concern) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Request'),
        content: Text(
            'Are you sure you want to delete this consultation request?\n\n"$concern"'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete == true && mounted) {
      try {
        await FirebaseFirestore.instance
            .collection('consultations')
            .doc(docId)
            .delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Request deleted successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete: $e')),
          );
        }
      }
    }
  }
}

class _ReferredProductsList extends ConsumerWidget {
  const _ReferredProductsList({required this.productIds});
  final List<String> productIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(productsRepoProvider);
    final all = repo.all();
    final mapped = <Product>[];
    for (final id in productIds) {
      final p = all.where((e) => e.id == id);
      if (p.isNotEmpty) mapped.add(p.first);
    }
    if (mapped.isEmpty) {
      return const Text('Referred products will appear here once available.');
    }
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: mapped.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final p = mapped[i];
          return Container(
            width: 200,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: Theme.of(context).colorScheme.surface,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (p.imageUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(p.imageUrl!,
                        width: 48, height: 48, fit: BoxFit.cover),
                  )
                else
                  const SizedBox(width: 48, height: 48),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(p.brand,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(p.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }
}
