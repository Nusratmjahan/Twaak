import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:myskinapp/core/app_scaffold.dart';
import 'package:go_router/go_router.dart';
import 'package:myskinapp/core/theme.dart';
import 'package:myskinapp/providers.dart';
import 'package:myskinapp/services/ai_coach_service_gemini.dart';

class AICoachScreen extends ConsumerStatefulWidget {
  const AICoachScreen({super.key});

  @override
  ConsumerState<AICoachScreen> createState() => _AICoachScreenState();
}

class _AICoachScreenState extends ConsumerState<AICoachScreen> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _inputCtl = TextEditingController();
  final _svc = AICoachServiceGemini();

  bool _loading = true;
  String? _error;

  Map<String, dynamic> _profile = {};
  String? _reportText;
  XFile? _uploadedImage;
  String? _imageBase64;

  List<String> _questions = [];
  Map<String, dynamic>? _recos;
  List<String> _safetyNotes = [];

  final List<Map<String, String>> _qa = [];

  int _callsToday = 0; // basic rate-limit counter (memory only)
  DateTime? _callsDate; // track date for reset

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final user = _auth.currentUser!;
      final doc = await _db.collection('users').doc(user.uid).get();
      final data = doc.data() ?? {};
      _profile = data;
      // Load persisted usage
      final usage = data['aiUsage'] as Map<String, dynamic>?;
      if (usage != null) {
        final ts = usage['date'] as Timestamp?;
        final count = usage['count'] as int?;
        if (ts != null) {
          _callsDate = ts.toDate();
        }
        if (count != null) {
          _callsToday = count;
        }
      }
      await _askAI(initial: true);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _askAI({bool initial = false}) async {
    // Reset usage if date changed
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final last = _callsDate == null
        ? null
        : DateTime(_callsDate!.year, _callsDate!.month, _callsDate!.day);
    if (last == null || last.isBefore(today)) {
      _callsToday = 0;
      _callsDate = today;
    }

    if (_callsToday >= 5 && !initial) {
      setState(() {
        _error = 'Daily AI limit reached. Try again tomorrow.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = _auth.currentUser!;

      final contextJson = {
        'userId': user.uid,
        'profile': {
          'skinType': _profile['skinType'],
          'concerns': _profile['concerns'],
          'sensitivities': _profile['sensitivities'],
          'budget': _profile['budget'],
          'climate': _profile['climate'],
          'experience': _profile['experience'],
          'goals': _profile['goals'],
          'region': _profile['region'],
        },
        'userReportText': _reportText,
        'conversation': _qa,
      };
      final resp = await _svc.generate(
        contextJson: contextJson,
        imageBase64: _imageBase64,
      );

      final needMore = resp['need_more_info'] == true;
      _questions =
          (resp['questions'] as List?)?.map((e) => e.toString()).toList() ?? [];
      _recos =
          needMore ? null : (resp['recommendations'] as Map<String, dynamic>?);
      _safetyNotes =
          (resp['safety_notes'] as List?)?.map((e) => e.toString()).toList() ??
              [];

      // Note: No auto-save to journal here. Saving occurs only when the user
      // explicitly taps the "Save to Journal" button.

      if (!initial) {
        _callsToday += 1;
        _callsDate = today;
        // Persist usage to Firestore
        await _db.collection('users').doc(user.uid).set({
          'aiUsage': {
            'count': _callsToday,
            'date': Timestamp.fromDate(today),
          }
        }, SetOptions(merge: true));
      }

      setState(() {
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _submitAnswer() async {
    final answer = _inputCtl.text.trim();
    if (answer.isEmpty) return;
    final lastQ = _questions.isNotEmpty ? _questions.first : 'User answer';
    _qa.add({'role': 'user', 'q': lastQ, 'a': answer});
    _inputCtl.clear();

    _maybeAbsorbIntoProfile(lastQ, answer);

    await _askAI();
  }

  void _maybeAbsorbIntoProfile(String question, String answer) {
    final a = answer.toLowerCase();
    if (question.toLowerCase().contains('skin type')) {
      final options = ['oily', 'dry', 'normal', 'combination'];
      for (final o in options) {
        if (a.contains(o)) _profile['skinType'] = o;
      }
    }
    if (question.toLowerCase().contains('concern')) {
      _profile['concerns'] = answer.split(',').map((e) => e.trim()).toList();
    }
    if (question.toLowerCase().contains('sensitiv')) {
      _profile['sensitivities'] =
          answer.split(',').map((e) => e.trim()).toList();
    }
    if (question.toLowerCase().contains('budget')) {
      final tiers = ['low', 'mid', 'high'];
      for (final t in tiers) {
        if (a.contains(t)) _profile['budget'] = t;
      }
    }
    if (question.toLowerCase().contains('climate') ||
        question.toLowerCase().contains('region')) {
      final climates = ['humid', 'dry', 'temperate', 'cold', 'hot'];
      for (final c in climates) {
        if (a.contains(c)) _profile['climate'] = c;
      }
      _profile['region'] = answer;
    }
    if (question.toLowerCase().contains('experience')) {
      final levels = ['beginner', 'intermediate', 'advanced'];
      for (final l in levels) {
        if (a.contains(l)) _profile['experience'] = l;
      }
    }
    if (question.toLowerCase().contains('goal')) {
      _profile['goals'] = answer.split(',').map((e) => e.trim()).toList();
    }
  }

  Future<void> _pickImage() async {
    // Show dialog to choose between camera and gallery
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Upload Photo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.teal[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.camera_alt, color: Colors.teal[700]),
              ),
              title: const Text('Take Photo'),
              subtitle: const Text('Use camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.teal[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.photo_library, color: Colors.teal[700]),
              ),
              title: const Text('Choose from Gallery'),
              subtitle: const Text('Select existing photo'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (source == null) return;

    try {
      final picker = ImagePicker();

      // For web platform, use preferredCameraDevice to hint at front camera
      final image = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 70,
        preferredCameraDevice: CameraDevice.front,
      );

      if (image == null) return;

      setState(() {
        _uploadedImage = image;
        _loading = true;
      });

      // Convert image to base64
      final bytes = await image.readAsBytes();
      final base64String = base64Encode(bytes);

      setState(() {
        _imageBase64 = base64String;
      });

      // Automatically trigger AI analysis with the image
      await _askAI();
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to process image: ${e.toString()}';
      });
    }
  }

  void _removeImage() {
    setState(() {
      _uploadedImage = null;
      _imageBase64 = null;
    });
  }

  Future<void> _saveToJournal() async {
    if (_recos == null) return;
    final title = (_recos!['headline'] as String?) ?? 'SKin AI recommendation';
    // Try to extract product IDs from recommendation options if present
    final productIds = <String>[];
    void collect(dynamic section) {
      if (section is List) {
        for (final step in section) {
          final opts = (step is Map) ? step['options'] as List? : null;
          if (opts != null) {
            for (final o in opts) {
              if (o is Map) {
                final pid = o['id']?.toString();
                if (pid != null &&
                    pid.isNotEmpty &&
                    !productIds.contains(pid)) {
                  productIds.add(pid);
                }
              }
            }
          }
        }
      }
    }

    final routine = (_recos!['routine'] as Map?) ?? const {};
    collect(routine['am']);
    collect(routine['pm']);
    try {
      await ref.read(journalRepoProvider).addRecommendation(
          title: title,
          productIds: productIds,
          recommendation: Map<String, dynamic>.from(_recos!));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Saved to Journal')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    }
  }

  // Text-only mode: no image note support

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = Theme.of(context).extension<AppTokens>();

    final header = Padding(
      padding: EdgeInsets.fromLTRB(tokens?.space.lg ?? 16,
          tokens?.space.lg ?? 16, tokens?.space.lg ?? 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
              avatar: const Icon(Icons.memory, size: 16),
              label: Text('Model: ${_svc.lastModelId}')),
          Chip(
            avatar: const Icon(Icons.timer, size: 16),
            label: Text('Today: $_callsToday/5'),
            backgroundColor: cs.surfaceContainerHighest,
          ),
          TextButton.icon(
            onPressed: () => context.push('/profile/edit'),
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('Edit profile'),
          ),
        ],
      ),
    );

    final body = () {
      if (_loading) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                _imageBase64 != null
                    ? 'Analyzing your skin photo...\nThis may take up to 60 seconds.'
                    : 'Getting personalized recommendations...',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      }
      if (_error != null) return Center(child: Text('Error: $_error'));

      if (_recos != null) {
        final rec = _recos!;
        return ListView(
          padding: EdgeInsets.only(
              left: tokens?.space.lg ?? 16,
              right: tokens?.space.lg ?? 16,
              bottom: tokens?.space.lg ?? 16),
          children: [
            header,
            const SizedBox(height: 16),

            // Headline Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.purple.shade400, Colors.blue.shade400],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.purple.shade200.withOpacity(0.5),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.white, size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (rec['headline'] as String?) ??
                              'Your tailored routine',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Why Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb,
                          color: Colors.blue.shade700, size: 22),
                      const SizedBox(width: 8),
                      Text('Why This Routine?',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                  color: Colors.blue.shade700,
                                  fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...((rec['why'] as List?) ?? []).map<Widget>((w) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('✨ ', style: TextStyle(fontSize: 16)),
                            Expanded(
                              child: Text(
                                w.toString(),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.blue.shade900,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),

            const SizedBox(height: 16),
            _routineSection('AM', rec, 'am'),
            const SizedBox(height: 16),
            _routineSection('PM', rec, 'pm'),

            const SizedBox(height: 16),

            // Tips & Adjustments Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade300, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tips_and_updates,
                          color: Colors.amber.shade800, size: 22),
                      const SizedBox(width: 8),
                      Text('Tips & Adjustments',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                  color: Colors.amber.shade900,
                                  fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...((rec['tipsAndAdjustments'] as List?) ?? [])
                      .map<Widget>((w) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('💡 ', style: TextStyle(fontSize: 16)),
                                Expanded(
                                  child: Text(
                                    w.toString(),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.amber.shade900,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )),
                ],
              ),
            ),
            if ((rec['homeRemedies'] as List?)?.isNotEmpty ?? false) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green.shade50, Colors.teal.shade50],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade300, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.green.shade100,
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.spa, color: Colors.green.shade700, size: 24),
                        const SizedBox(width: 8),
                        Text('Natural Home Remedies',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                    color: Colors.green.shade700,
                                    fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...((rec['homeRemedies'] as List).map<Widget>((remedy) {
                      final r = remedy as Map<String, dynamic>;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('🌿 ${r['remedy']}',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Colors.green.shade800)),
                            const SizedBox(height: 6),
                            Text('How to use: ${r['howToUse']}',
                                style: TextStyle(
                                    fontSize: 13, color: Colors.grey.shade800)),
                            const SizedBox(height: 4),
                            Text('Benefits: ${r['benefits']}',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.green.shade700,
                                    fontStyle: FontStyle.italic)),
                            if (r['caution'] != null) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('⚠️ ${r['caution']}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.orange.shade900)),
                              ),
                            ],
                          ],
                        ),
                      );
                    })),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Track in Journal Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.indigo.shade200, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.book, color: Colors.indigo.shade700, size: 22),
                      const SizedBox(width: 8),
                      Text('Track in Journal',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                  color: Colors.indigo.shade700,
                                  fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...((rec['journalTrack'] as List?) ?? [])
                      .map<Widget>((w) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('📝 ', style: TextStyle(fontSize: 16)),
                                Expanded(
                                  child: Text(
                                    w.toString(),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.indigo.shade900,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )),
                ],
              ),
            ),
            if ((rec['consultAdvice'] as List?)?.isNotEmpty ?? false) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.red.shade50, Colors.orange.shade50],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade400, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.shade200,
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: Colors.red.shade700, size: 28),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('⚠️ IMPORTANT: Consult a Doctor',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                      color: Colors.red.shade700,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...((rec['consultAdvice'] as List)).map<Widget>((w) =>
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('🏥 ', style: TextStyle(fontSize: 16)),
                                    Expanded(
                                      child: Text(
                                        w.toString(),
                                        style: TextStyle(
                                          color: Colors.red.shade900,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_safetyNotes.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.purple.shade200, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield,
                            color: Colors.purple.shade700, size: 22),
                        const SizedBox(width: 8),
                        Text('Safety Notes',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                    color: Colors.purple.shade700,
                                    fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._safetyNotes.map((s) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('🛡️ ', style: TextStyle(fontSize: 16)),
                              Expanded(
                                child: Text(
                                  s,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.purple.shade900,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
                onPressed: _saveToJournal,
                icon: const Icon(Icons.save),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                label: const Text('Save to Journal',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        );
      }

      return SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
              left: tokens?.space.lg ?? 16,
              right: tokens?.space.lg ?? 16,
              top: tokens?.space.lg ?? 16,
              bottom: MediaQuery.of(context).viewInsets.bottom +
                  (tokens?.space.lg ?? 16)),
          child: Column(
            children: [
              header,
              const SizedBox(height: 12),
              Text('Let\'s personalize your routine with Skin AI.',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),

              // Image upload section
              if (_uploadedImage != null) ...[
                Card(
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxHeight: 300,
                              ),
                              child: FutureBuilder<List<int>>(
                                future: _uploadedImage!.readAsBytes(),
                                builder: (context, snapshot) {
                                  if (snapshot.hasData) {
                                    return Image.memory(
                                      Uint8List.fromList(snapshot.data!),
                                      width: double.infinity,
                                      fit: BoxFit.contain,
                                    );
                                  }
                                  return Container(
                                    height: 200,
                                    width: double.infinity,
                                    color: Colors.grey[300],
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: _removeImage,
                              tooltip: 'Remove image',
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.red[700],
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        color: Colors.teal[50],
                        child: Row(
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.teal[600]!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'AI analyzing your skin photo...',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: Colors.teal[900],
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.teal[300]!, width: 2),
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.teal[50],
                  ),
                  child: Column(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.add_photo_alternate, size: 28),
                        label: const Text('Upload Skin Photo',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.teal[700],
                          side: BorderSide.none,
                          padding: const EdgeInsets.symmetric(
                              vertical: 20, horizontal: 16),
                          minimumSize: const Size(double.infinity, 60),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline,
                                size: 16, color: Colors.teal[600]),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Upload a clear photo of your skin concern for better AI analysis',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Colors.teal[800],
                                      fontSize: 12,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              ..._questions.map((q) => ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: Text(q),
                  )),
              const SizedBox(height: 24),
              TextField(
                controller: _inputCtl,
                decoration: const InputDecoration(
                  hintText: 'Type your answer...',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submitAnswer(),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                    onPressed: _submitAnswer, child: const Text('Send')),
              )
            ],
          ),
        ),
      );
    }();

    return AppScaffold(title: 'SKin AI', body: body);
  }

  Widget _routineSection(String title, Map<String, dynamic> rec, String which) {
    final routine = (rec['routine'] as Map?)?[which] as List? ?? [];
    final isAM = title == 'AM';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isAM
              ? [Colors.orange.shade50, Colors.yellow.shade50]
              : [Colors.indigo.shade50, Colors.purple.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isAM ? Colors.orange.shade300 : Colors.indigo.shade300,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: isAM ? Colors.orange.shade100 : Colors.indigo.shade100,
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isAM ? Icons.wb_sunny : Icons.nightlight_round,
                color: isAM ? Colors.orange.shade700 : Colors.indigo.shade700,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                '$title Routine',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isAM
                          ? Colors.orange.shade700
                          : Colors.indigo.shade700,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...routine.map<Widget>((step) {
            final options = (step['options'] as List?) ?? [];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isAM ? Colors.orange.shade200 : Colors.indigo.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${step['step']}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isAM
                          ? Colors.orange.shade800
                          : Colors.indigo.shade800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${step['guidance']}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                  if (options.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...options.take(3).map<Widget>((o) {
                      final name = (o['name'] ?? '') as String;
                      final ing = (o['ingredientFocus'] ?? '') as String;
                      final tier = (o['priceTier'] ?? '') as String;
                      final how = (o['howToUse'] ?? '') as String;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isAM
                              ? Colors.orange.shade50
                              : Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (name.isNotEmpty)
                              Text(
                                name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              '🧪 Active: $ing',
                              style: TextStyle(
                                fontSize: 12,
                                color: isAM
                                    ? Colors.orange.shade900
                                    : Colors.indigo.shade900,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            Text(
                              '💰 Price: $tier',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade600),
                            ),
                            Text(
                              '📋 $how',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }
}
