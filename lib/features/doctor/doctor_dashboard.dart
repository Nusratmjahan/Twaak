import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:myskinapp/providers.dart';
import 'package:myskinapp/services/cloudinary_service.dart';

/// A minimal Doctor Dashboard for Option A prototype.
/// Shows consultation requests from Firestore and allows adding a short report
/// with optional photo URLs (data URLs or http links). This keeps the UI simple
/// and avoids Firebase Storage to keep the prototype fast.
class DoctorDashboard extends ConsumerStatefulWidget {
  const DoctorDashboard({super.key});

  @override
  ConsumerState<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends ConsumerState<DoctorDashboard> {
  final _fire = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        final shouldLogout = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Sign Out'),
            content: const Text('Do you want to sign out and exit?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        );

        if (shouldLogout == true) {
          await _auth.signOut();
          // Auth state streams will automatically update and redirect to /auth
          // No need to manually clear state or navigate
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Doctor Dashboard'),
          backgroundColor: Colors.teal[700],
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Products',
              icon: const Icon(Icons.inventory_2),
              onPressed: () {
                try {
                  context.push('/products');
                } catch (_) {
                  // ignore in environments without go_router
                }
              },
            ),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings),
              onPressed: () {
                try {
                  context.push('/settings');
                } catch (_) {}
              },
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'logout') {
                  await _auth.signOut();
                  // Auth state will automatically redirect via router
                }
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'logout', child: Text('Logout')),
              ],
            ),
          ],
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _fire.collection('consultations').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData)
              return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs
              ..sort((a, b) {
                final at = a.data()['createdAt'] as Timestamp?;
                final bt = b.data()['createdAt'] as Timestamp?;
                final aMs = at?.millisecondsSinceEpoch ?? 0;
                final bMs = bt?.millisecondsSinceEpoch ?? 0;
                return bMs.compareTo(aMs);
              });
            if (docs.isEmpty)
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.medical_information_outlined,
                        size: 64, color: Colors.teal[300]),
                    const SizedBox(height: 16),
                    Text('No consultations yet',
                        style: TextStyle(color: Colors.grey[600])),
                  ],
                ),
              );
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final doc = docs[i];
                final data = doc.data();
                final email = data['email'] as String? ?? 'Unknown';
                final concern = data['concern'] as String? ?? '';
                final notes = data['notes'] as String? ?? '';
                final photos =
                    (data['photos'] as List<dynamic>?)?.cast<String>() ??
                        <String>[];
                final status = data['status'] as String? ?? 'open';
                final pending = (data['photosPending'] as num?)?.toInt() ?? 0;
                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.teal[100]!, width: 1),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(concern,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                color: Colors.teal[900])),
                        const SizedBox(height: 6),
                        Text('From: $email',
                            style: TextStyle(color: Colors.grey[700])),
                        const SizedBox(height: 6),
                        if (notes.isNotEmpty)
                          Text(notes,
                              style: TextStyle(color: Colors.grey[600])),
                        if (pending > 0) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.teal[600]!),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('Uploading photos... $pending remaining',
                                  style: TextStyle(color: Colors.teal[700])),
                            ],
                          ),
                        ],
                        if (photos.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 80,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: photos.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, j) {
                                final p = photos[j];
                                return GestureDetector(
                                  onTap: () => _openImage(context, p),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      width: 80,
                                      height: 80,
                                      decoration: BoxDecoration(
                                        color: Colors.teal[50],
                                        border: Border.all(
                                          color: Colors.teal[200]!,
                                          width: 1,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      alignment: Alignment.center,
                                      child: Image.network(
                                        p,
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 80,
                                          height: 80,
                                          color: Colors.grey,
                                          child: const Icon(Icons.broken_image),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () =>
                                  _showAddReportDialog(doc.id, data),
                              icon: const Icon(Icons.note_add_outlined),
                              label: const Text('Add report'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.teal[600],
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: (data['report'] != null &&
                                      (data['report'] as String).isNotEmpty)
                                  ? () => _deleteReport(doc.id, data)
                                  : null,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Delete report'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red[700],
                                side: BorderSide(color: Colors.red[300]!),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _showReferProductsDialog(doc.id, data),
                              icon: const Icon(Icons.recommend_outlined),
                              label: const Text('Refer products'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.teal[700],
                                side: BorderSide(color: Colors.teal[300]!),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                            Chip(
                              label: Text('Status: $status'),
                              backgroundColor: status == 'reported'
                                  ? Colors.green[100]
                                  : Colors.teal[50],
                              labelStyle: TextStyle(
                                color: status == 'reported'
                                    ? Colors.green[900]
                                    : Colors.teal[900],
                                fontWeight: FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: status == 'reported'
                                    ? Colors.green[300]!
                                    : Colors.teal[200]!,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _openImage(BuildContext context, String url) {
    showDialog<void>(
        context: context,
        builder: (ctx) {
          return Dialog(
              insetPadding: const EdgeInsets.all(12),
              child: InteractiveViewer(
                  child: Image.network(url, fit: BoxFit.contain)));
        });
  }

  void _showAddReportDialog(String docId, Map<String, dynamic> consultation) {
    final reportController = TextEditingController();
    final photoController = TextEditingController();
    showDialog<void>(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            title: const Text('Add Report'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: reportController,
                    decoration: const InputDecoration(labelText: 'Report')),
                TextField(
                    controller: photoController,
                    decoration: const InputDecoration(
                        labelText: 'Photo URL (optional)')),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal[600],
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final report = reportController.text.trim();
                    final photo = photoController.text.trim();
                    final updates = <String, dynamic>{
                      'report': report,
                      'status': 'reported',
                      'updatedAt': FieldValue.serverTimestamp(),
                      // Clearing pending so the user UI doesn't show stuck uploading
                      'photosPending': 0,
                    };

                    // Prepare merged photos
                    final existing = (consultation['photos'] as List<dynamic>?)
                            ?.cast<String>() ??
                        <String>[];
                    final merged = List<String>.from(existing);

                    if (photo.isNotEmpty) {
                      String? finalUrl;
                      try {
                        if (photo.startsWith('data:')) {
                          // Upload data URL to Cloudinary under consultations/{uid}
                          final uid = consultation['uid'] as String?;
                          if (uid == null || uid.isEmpty) {
                            throw Exception(
                                'Missing consultation UID for storage path');
                          }
                          final cloud = CloudinaryService();
                          finalUrl = await cloud.uploadDataUrl(
                            photo,
                            folder: 'consultations/$uid',
                          );
                        } else if (photo.startsWith('http')) {
                          finalUrl = photo;
                        } else if (photo.startsWith('blob:')) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text(
                                  'blob: links cannot be saved from the doctor page. Paste an https URL or a data: URL.')));
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text(
                                  'Unsupported photo format. Use https:// or a data: URL.')));
                        }
                      } catch (e) {
                        debugPrint('Doctor photo handling failed: $e');
                      }

                      if (finalUrl != null && finalUrl.isNotEmpty) {
                        if (!merged.contains(finalUrl)) merged.add(finalUrl);
                      }
                    }

                    updates['photos'] = merged;

                    await _fire
                        .collection('consultations')
                        .doc(docId)
                        .update(updates);
                    debugPrint(
                        'Doctor updated consultation $docId with report');

                    // Also write a copy under users/{uid}/consultationReports/{docId}
                    final targetUid = consultation['uid'] as String?;
                    if (targetUid != null && targetUid.isNotEmpty) {
                      try {
                        await _fire
                            .collection('users')
                            .doc(targetUid)
                            .collection('consultationReports')
                            .doc(docId)
                            .set({
                          'report': report,
                          'photos': updates['photos'] ?? <String>[],
                          'createdAt': FieldValue.serverTimestamp(),
                          'consultationId': docId,
                        });
                        debugPrint(
                            'Wrote user report copy for $targetUid / $docId');
                      } catch (e) {
                        debugPrint('Failed to write user report copy: $e');
                      }
                    }

                    if (Navigator.canPop(ctx)) Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Report saved')));
                  },
                  child: const Text('Save')),
            ],
          );
        });
  }

  Future<void> _deleteReport(
      String docId, Map<String, dynamic> consultation) async {
    try {
      await _fire.collection('consultations').doc(docId).update({
        'report': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final targetUid = consultation['uid'] as String?;
      if (targetUid != null && targetUid.isNotEmpty) {
        await _fire
            .collection('users')
            .doc(targetUid)
            .collection('consultationReports')
            .doc(docId)
            .set({'report': FieldValue.delete()}, SetOptions(merge: true));
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Report deleted')));
      }
    } catch (e) {
      debugPrint('Failed to delete report: $e');
    }
  }

  void _showReferProductsDialog(
      String docId, Map<String, dynamic> consultation) {
    final products = ref.read(productsRepoProvider).all();
    final selected = <String>{
      ...((consultation['referredProductIds'] as List<dynamic>?)
              ?.cast<String>() ??
          const <String>[])
    };
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: Colors.grey[50],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.teal[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.recommend_outlined,
                      color: Colors.teal[700], size: 24),
                ),
                const SizedBox(width: 12),
                const Text('Refer products',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 480,
              height: 450,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selected.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.teal[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.teal[200]!),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle,
                              color: Colors.teal[700], size: 20),
                          const SizedBox(width: 8),
                          Text(
                            '${selected.length} product${selected.length == 1 ? '' : 's'} selected',
                            style: TextStyle(
                              color: Colors.teal[900],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.separated(
                      itemCount: products.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final p = products[i];
                        final isSelected = selected.contains(p.id);
                        return Container(
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.teal[50] : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.teal[300]!
                                  : Colors.grey[200]!,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: CheckboxListTile(
                            value: isSelected,
                            activeColor: Colors.teal[600],
                            checkColor: Colors.white,
                            title: Text(
                              '${p.brand} — ${p.name}',
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: Colors.grey[900],
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[200],
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      p.category,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '৳${p.price.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.teal[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  selected.add(p.id);
                                } else {
                                  selected.remove(p.id);
                                }
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[700],
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.teal[600],
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  elevation: 0,
                ),
                icon: const Icon(Icons.check, size: 20),
                onPressed: () async {
                  try {
                    await _fire.collection('consultations').doc(docId).update({
                      'referredProductIds': selected.toList(),
                      'updatedAt': FieldValue.serverTimestamp(),
                    });
                    final targetUid = consultation['uid'] as String?;
                    if (targetUid != null && targetUid.isNotEmpty) {
                      await _fire
                          .collection('users')
                          .doc(targetUid)
                          .collection('consultationReports')
                          .doc(docId)
                          .set({'referredProductIds': selected.toList()},
                              SetOptions(merge: true));
                    }
                    if (mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(
                            '${selected.length} product${selected.length == 1 ? '' : 's'} referred successfully'),
                        backgroundColor: Colors.teal[700],
                      ));
                    }
                  } catch (e) {
                    debugPrint('Failed to refer products: $e');
                  }
                },
                label: const Text('Save'),
              ),
            ],
          );
        });
      },
    );
  }
}
