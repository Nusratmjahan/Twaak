import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileEditorScreen extends StatefulWidget {
  const ProfileEditorScreen({super.key});

  @override
  State<ProfileEditorScreen> createState() => _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends State<ProfileEditorScreen> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  final _skinTypeCtl = TextEditingController();
  final _concernsCtl = TextEditingController();
  final _sensCtl = TextEditingController();
  final _budgetCtl = TextEditingController();
  final _climateCtl = TextEditingController();
  final _experienceCtl = TextEditingController();
  final _goalsCtl = TextEditingController();
  final _regionCtl = TextEditingController();

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final uid = _auth.currentUser!.uid;
      final doc = await _db.collection('users').doc(uid).get();
      final data = doc.data() ?? {};
      _skinTypeCtl.text = (data['skinType'] ?? '').toString();
      _concernsCtl.text = ((data['concerns'] as List?)?.join(', ') ?? '');
      _sensCtl.text = ((data['sensitivities'] as List?)?.join(', ') ?? '');
      _budgetCtl.text = (data['budget'] ?? '').toString();
      _climateCtl.text = (data['climate'] ?? '').toString();
      _experienceCtl.text = (data['experience'] ?? '').toString();
      _goalsCtl.text = ((data['goals'] as List?)?.join(', ') ?? '');
      _regionCtl.text = (data['region'] ?? '').toString();
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    try {
      final uid = _auth.currentUser!.uid;
      await _db.collection('users').doc(uid).set({
        'skinType':
            _skinTypeCtl.text.trim().isEmpty ? null : _skinTypeCtl.text.trim(),
        'concerns': _concernsCtl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'sensitivities': _sensCtl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'budget':
            _budgetCtl.text.trim().isEmpty ? null : _budgetCtl.text.trim(),
        'climate':
            _climateCtl.text.trim().isEmpty ? null : _climateCtl.text.trim(),
        'experience': _experienceCtl.text.trim().isEmpty
            ? null
            : _experienceCtl.text.trim(),
        'goals': _goalsCtl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'region':
            _regionCtl.text.trim().isEmpty ? null : _regionCtl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile saved')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_error != null)
      return Scaffold(body: Center(child: Text('Error: $_error')));

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile for SKin AI')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field('Skin Type (oily, dry, normal, combination)', _skinTypeCtl),
          _field('Top concerns (comma-separated)', _concernsCtl),
          _field('Sensitivities/allergies (comma-separated)', _sensCtl),
          _field('Budget (low, mid, high)', _budgetCtl),
          _field(
              'Climate/Region (humid, dry, etc. or city/region)', _climateCtl),
          _field(
              'Experience (beginner, intermediate, advanced)', _experienceCtl),
          _field('Goals (comma-separated)', _goalsCtl),
          _field('Region (optional free text)', _regionCtl),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController ctl) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctl,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
