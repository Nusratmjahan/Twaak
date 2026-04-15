import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:myskinapp/data/models/journal_entry.dart';
import 'package:myskinapp/providers.dart';
// ...existing imports...
import 'dart:convert';
import 'dart:io' as io;
import 'package:flutter/foundation.dart' show kIsWeb;

// Simple in-memory journal UI: photos are stored as URLs/data-URIs and reviews are
// handled by the ReviewsRepository (separate).

class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(journalRepoProvider);
    final authState = ref.watch(authStateProvider);
    final user = authState.when(
      data: (u) => u,
      loading: () => null,
      error: (_, __) => null,
    );
    final uid = user?.uid;
    final entries = repo.lastDays(14);
    final productsRepo = ref.watch(productsRepoProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Journal')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Text("Signed in: ${uid ?? 'no'}"),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final JournalEntry e = entries[i];
                final key = e.dateIso;
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (e.title != null)
                                    Text(e.title!,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                  Text(e.dateIso,
                                      style: const TextStyle(
                                          fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_calendar),
                              tooltip: 'Change date',
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.tryParse(e.dateIso) ??
                                      DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  final newIso =
                                      picked.toIso8601String().split('T').first;
                                  ref
                                      .read(journalRepoProvider)
                                      .changeDate(e.dateIso, newIso);
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              tooltip: 'Delete entry',
                              onPressed: () => _deleteJournalEntry(
                                  context, ref, e.dateIso, e.title),
                            ),
                            Checkbox(
                              value: e.checked,
                              onChanged: (_) {
                                ref.read(journalRepoProvider).toggle(key);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (e.photos.isNotEmpty) ...[
                          SizedBox(
                            height: 80,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: e.photos.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, pi) {
                                final url = e.photos[pi];
                                Widget img;
                                if (url.startsWith('http') ||
                                    url.startsWith('https')) {
                                  img = Image.network(url,
                                      width: 80,
                                      height: 80,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                          width: 80,
                                          height: 80,
                                          color: Colors.grey,
                                          child:
                                              const Icon(Icons.broken_image)));
                                } else if (url.startsWith('data:')) {
                                  try {
                                    final comma = url.indexOf(',');
                                    final base64Data = url.substring(comma + 1);
                                    final bytes = base64Decode(base64Data);
                                    img = Image.memory(bytes,
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.cover);
                                  } catch (_) {
                                    img = Container(
                                        width: 80,
                                        height: 80,
                                        color: Colors.grey,
                                        child: const Icon(Icons.broken_image));
                                  }
                                } else if (!kIsWeb &&
                                    (url.startsWith('/') ||
                                        url.startsWith('file:'))) {
                                  try {
                                    final file = io.File(url);
                                    img = Image.file(file,
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.cover);
                                  } catch (_) {
                                    img = Container(
                                        width: 80,
                                        height: 80,
                                        color: Colors.grey,
                                        child: const Icon(Icons.broken_image));
                                  }
                                } else {
                                  img = Container(
                                      width: 80,
                                      height: 80,
                                      color: Colors.grey,
                                      child: const Icon(Icons.broken_image));
                                }

                                return GestureDetector(
                                  onTap: () => _openImage(context, url),
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: img),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            FilledButton.icon(
                              onPressed: () =>
                                  _showAddReviewChoice(context, key),
                              icon: const Icon(Icons.rate_review),
                              label: const Text('Write Review'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: uid == null
                                  ? () {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'Please sign in to upload images')));
                                    }
                                  : () async {
                                      final progressNotifier =
                                          ValueNotifier<double>(0.0);
                                      final statusNotifier =
                                          ValueNotifier<String>('Starting...');

                                      // show a progress dialog with percentage that listens to the notifier
                                      showDialog<void>(
                                          context: context,
                                          barrierDismissible: true,
                                          builder: (ctx) {
                                            return Dialog(
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(16),
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    ValueListenableBuilder<
                                                        double>(
                                                      valueListenable:
                                                          progressNotifier,
                                                      builder:
                                                          (context, value, _) {
                                                        final pct = (value *
                                                                100)
                                                            .toStringAsFixed(0);
                                                        return ValueListenableBuilder<
                                                            String>(
                                                          valueListenable:
                                                              statusNotifier,
                                                          builder: (ctx, status,
                                                              __) {
                                                            final lower = status
                                                                .toLowerCase();
                                                            final snapshotActive = lower
                                                                    .contains(
                                                                        'storage snapshot') ||
                                                                lower.contains(
                                                                    'running') ||
                                                                lower.contains(
                                                                    'uploading');
                                                            // If storage reports a snapshot but
                                                            // transferred bytes are still zero,
                                                            // show an indeterminate linear bar so
                                                            // the UI clearly indicates activity
                                                            // (better than a small circular spinner).
                                                            final showIndeterminate =
                                                                snapshotActive &&
                                                                    value <=
                                                                        0.01;
                                                            return Column(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                if (showIndeterminate)
                                                                  const LinearProgressIndicator()
                                                                else if (value <=
                                                                    0.001)
                                                                  const SizedBox(
                                                                      height:
                                                                          48,
                                                                      width: 48,
                                                                      child:
                                                                          CircularProgressIndicator())
                                                                else
                                                                  LinearProgressIndicator(
                                                                      value:
                                                                          value),
                                                                const SizedBox(
                                                                    height: 12),
                                                                Text(status
                                                                        .isNotEmpty
                                                                    ? status
                                                                    : 'Uploading... $pct%'),
                                                              ],
                                                            );
                                                          },
                                                        );
                                                      },
                                                    ),
                                                    const SizedBox(height: 12),
                                                    Align(
                                                      alignment:
                                                          Alignment.centerRight,
                                                      child: TextButton(
                                                          onPressed: () {
                                                            Navigator.pop(ctx);
                                                          },
                                                          child: const Text(
                                                              'Cancel')),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          });

                                      try {
                                        statusNotifier.value =
                                            'Picking image...';
                                        // Add a UI-level timeout slightly larger than the
                                        // storage timeout so this dialog can't hang forever.
                                        statusNotifier.value =
                                            'Uploading image...';
                                        await ref
                                            .read(journalRepoProvider)
                                            .addPhoto(key, onProgress: (p) {
                                          progressNotifier.value =
                                              p.clamp(0.0, 1.0);
                                          // show percentage while progress is meaningful
                                          if (p > 0.01) {
                                            statusNotifier.value =
                                                'Uploading ${(p * 100).toStringAsFixed(0)}%';
                                          }
                                        }, onStatus: (s) {
                                          // show storage snapshot messages in the dialog
                                          statusNotifier.value = s;
                                        }).timeout(const Duration(seconds: 75),
                                                onTimeout: () {
                                          throw Exception(
                                              'Upload took too long (UI timeout).');
                                        });

                                        statusNotifier.value = 'Finalizing...';
                                        Navigator.pop(
                                            context); // dismiss progress
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(const SnackBar(
                                                content:
                                                    Text('Image uploaded')));
                                      } catch (e) {
                                        Navigator.pop(
                                            context); // dismiss progress
                                        final friendly =
                                            _formatUploadException(e);
                                        showDialog<void>(
                                            context: context,
                                            builder: (dctx) {
                                              return AlertDialog(
                                                title:
                                                    const Text('Upload failed'),
                                                content: SingleChildScrollView(
                                                  child: ListBody(children: [
                                                    Text(friendly),
                                                    const SizedBox(height: 12),
                                                    const Text(
                                                        'Troubleshooting: ensure you are signed in and have a stable network connection. If uploads keep failing, verify your Cloudinary upload preset and try again.'),
                                                  ]),
                                                ),
                                                actions: [
                                                  TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(dctx),
                                                      child: const Text('OK'))
                                                ],
                                              );
                                            });
                                      } finally {
                                        progressNotifier.dispose();
                                        statusNotifier.dispose();
                                      }
                                    },
                              icon: const Icon(Icons.add_a_photo),
                              label: const Text('Add Photo'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // If this entry is a recommendation, show its saved AI content
                        if (e.type == JournalEntryType.recommendation &&
                            e.title != null) ...[
                          const SizedBox(height: 8),
                          Text('SKin AI recommendation',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ],
                        if (e.type == JournalEntryType.recommendation &&
                            e.recommendation != null) ...[
                          const SizedBox(height: 6),
                          _AIBodyView(reco: e.recommendation!),
                        ],
                        // If this entry is a recommendation, show its suggested products
                        if (e.type == JournalEntryType.recommendation &&
                            e.productIds.isNotEmpty) ...[
                          const Text('Recommended products',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 72,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: e.productIds.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, si) {
                                final pid = e.productIds[si];
                                final allProducts = productsRepo.all();
                                final p = allProducts.isEmpty
                                    ? null
                                    : allProducts.firstWhere(
                                        (x) => x.id == pid,
                                        orElse: () => allProducts.first,
                                      );
                                if (p == null) {
                                  return const SizedBox.shrink();
                                }
                                return GestureDetector(
                                  onTap: () =>
                                      context.push('/products/${p.id}'),
                                  child: Container(
                                    width: 160,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color:
                                          Theme.of(context).colorScheme.surface,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(p.brand,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 4),
                                        Text(p.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text('Current streak: ${repo.streak()} day(s)'),
        ),
      ),
    );
  }

  void _showAddReviewChoice(BuildContext context, String dateIso) {
    showDialog<void>(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            title: const Text('Write review'),
            content: const Text(
                'Tap a suggested product to open its detail page and add a review.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('OK'))
            ],
          );
        });
  }

  void _openImage(BuildContext context, String url) {
    showDialog<void>(
        context: context,
        builder: (ctx) {
          Widget child;
          if (url.startsWith('http') || url.startsWith('https')) {
            child = Image.network(url, fit: BoxFit.contain);
          } else if (url.startsWith('data:')) {
            try {
              final comma = url.indexOf(',');
              final base64Data = url.substring(comma + 1);
              final bytes = base64Decode(base64Data);
              child = Image.memory(bytes, fit: BoxFit.contain);
            } catch (_) {
              child = const SizedBox.shrink();
            }
          } else if (!kIsWeb &&
              (url.startsWith('/') || url.startsWith('file:'))) {
            try {
              final file = io.File(url);
              child = Image.file(file, fit: BoxFit.contain);
            } catch (_) {
              child = const SizedBox.shrink();
            }
          } else {
            child = Image.network(url, fit: BoxFit.contain);
          }

          return Dialog(
            insetPadding: const EdgeInsets.all(12),
            child: InteractiveViewer(child: child),
          );
        });
  }

  // Convert various upload/firebase error messages into a short,
  // user-facing string. This ensures the UI doesn't show raw
  // FirebaseException messages like 'storage/canceled'.
  String _formatUploadException(Object e) {
    final s = e.toString();
    final lower = s.toLowerCase();
    if (s.contains('storage/canceled') ||
        lower.contains('user canceled') ||
        lower.contains('upload interrupted') ||
        lower.contains('canceled')) {
      return 'Upload interrupted (canceled). Please try again.';
    }
    // Fall back to the original message if nothing matches.
    return s;
  }
}

class _AIBodyView extends StatelessWidget {
  const _AIBodyView({required this.reco});
  final Map<String, dynamic> reco;

  @override
  Widget build(BuildContext context) {
    final headline = reco['headline'] as String?;
    final why = (reco['why'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final routine = (reco['routine'] as Map?) ?? const {};
    final List<dynamic> am = (routine['am'] as List?) ?? const <dynamic>[];
    final List<dynamic> pm = (routine['pm'] as List?) ?? const <dynamic>[];
    final tips = (reco['tipsAndAdjustments'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final homeRemedies = (reco['homeRemedies'] as List?) ?? const <dynamic>[];
    final journalTrack =
        (reco['journalTrack'] as List?)?.map((e) => e.toString()).toList() ??
            const <String>[];
    final consultAdvice =
        (reco['consultAdvice'] as List?)?.map((e) => e.toString()).toList() ??
            const <String>[];
    final notes =
        (reco['safety_notes'] as List?)?.map((e) => e.toString()).toList() ??
            const <String>[];

    Widget routineList(String title, List<dynamic> list) {
      final isAM = title == 'AM';
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isAM
                ? [Colors.orange.shade50, Colors.yellow.shade50]
                : [Colors.indigo.shade50, Colors.purple.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isAM ? Colors.orange.shade300 : Colors.indigo.shade300,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isAM ? Icons.wb_sunny : Icons.nightlight_round,
                  color: isAM ? Colors.orange.shade700 : Colors.indigo.shade700,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  '$title Routine',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color:
                        isAM ? Colors.orange.shade700 : Colors.indigo.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...list.take(3).map<Widget>((step) {
              if (step is! Map) return const SizedBox.shrink();
              final s = step['step']?.toString() ?? '';
              final g = step['guidance']?.toString() ?? '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $s: $g', style: TextStyle(fontSize: 13)),
              );
            }),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (headline != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple.shade400, Colors.blue.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    headline,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (why.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blue.shade200, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.lightbulb,
                        color: Colors.blue.shade700, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Why This Routine?',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...why.take(4).map((w) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('✨ $w', style: TextStyle(fontSize: 13)),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        routineList('AM', am),
        const SizedBox(height: 10),
        routineList('PM', pm),
        if (tips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade300, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.tips_and_updates,
                        color: Colors.amber.shade800, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Tips & Adjustments',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...tips.take(4).map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('💡 $t', style: TextStyle(fontSize: 13)),
                    )),
              ],
            ),
          ),
        ],
        if (homeRemedies.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.green.shade50, Colors.teal.shade50],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.green.shade300, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.spa, color: Colors.green.shade700, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Natural Home Remedies',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...homeRemedies.take(3).map<Widget>((remedy) {
                  if (remedy is! Map) return const SizedBox.shrink();
                  final name = remedy['remedy']?.toString() ?? '';
                  final howTo = remedy['howToUse']?.toString() ?? '';
                  final benefits = remedy['benefits']?.toString() ?? '';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🌿 $name',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Colors.green.shade800)),
                        if (howTo.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text('How: $howTo',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade700)),
                        ],
                        if (benefits.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text('Benefits: $benefits',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.green.shade700,
                                  fontStyle: FontStyle.italic)),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        if (journalTrack.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.indigo.shade200, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.book, color: Colors.indigo.shade700, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Track in Journal',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...journalTrack.take(3).map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('📝 $t', style: TextStyle(fontSize: 13)),
                    )),
              ],
            ),
          ),
        ],
        if (consultAdvice.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.red.shade50, Colors.orange.shade50],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.red.shade400, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '⚠️ IMPORTANT: Consult a Doctor',
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...consultAdvice.take(3).map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('🏥 $t',
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          )),
                    )),
              ],
            ),
          ),
        ],
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.purple.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.purple.shade200, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield, color: Colors.purple.shade700, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Safety Notes',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.purple.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...notes.take(4).map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('🛡️ $t', style: TextStyle(fontSize: 13)),
                    )),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

Future<void> _deleteJournalEntry(
    BuildContext context, WidgetRef ref, String dateIso, String? title) async {
  final displayText = title ?? dateIso;
  final shouldDelete = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete Entry'),
      content: Text(
          'Are you sure you want to delete this journal entry?\n\n"$displayText"'),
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

  if (shouldDelete == true) {
    try {
      await ref.read(journalRepoProvider).deleteEntry(dateIso);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entry deleted successfully')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e')),
        );
      }
    }
  }
}
