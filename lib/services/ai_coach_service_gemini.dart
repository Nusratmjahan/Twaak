import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:myskinapp/core/ai/ai_prompts.dart';
import 'package:myskinapp/services/groq_service.dart';

/// Service that uses Groq API (free, fast alternative to Gemini).
/// For production, move API key to server and proxy requests.
class AICoachServiceGemini {
  final GroqService _svc;
  String _lastModelId = 'llama-3.3-70b-versatile';
  String get lastModelId => _lastModelId;

  AICoachServiceGemini._(this._svc);

  factory AICoachServiceGemini({GroqService? svc}) {
    return AICoachServiceGemini._(svc ?? GroqService());
  }

  Future<Map<String, dynamic>> generate({
    required Map<String, dynamic> contextJson,
    String? imageBase64,
  }) async {
    final hasImage = imageBase64 != null && imageBase64.isNotEmpty;

    final userPrompt =
        '''USER CONTEXT (JSON):\n${jsonEncode(contextJson)}\n\nAPP SIGNALS:\n- hasUploadedImage: $hasImage\n- This system is text-only: do not claim visual diagnosis from image data.\n- Use user-reported symptoms, profile, and conversation only.\n\nEVALUATE CAREFULLY:\nIf you can identify skin type OR primary concern plus at least 1-2 additional details (climate, budget, sensitivities, experience, goals), provide recommendations now.\nIf critical info is missing (no skin type AND no concerns), ask 1-3 targeted questions.\n\nReturn ONLY valid JSON matching the required schema.\n''';

    // Use Groq API (free, fast, similar to Gemini 1.5 Flash)
    const modelId = 'llama-3.3-70b-versatile';

    try {
      final String text;

      // Vision models decommissioned by Groq - always use text mode
      // Text-only mode
      text = await _svc.generateTextWithSystem(
        systemPrompt: AICoachPrompts.system,
        userPrompt: userPrompt,
        temperature: 0.0,
        maxTokens: 2048, // Increased for home remedies section
      );
      _lastModelId = modelId;
      final decoded = _decodeResponseMap(text);
      return _normalizeResponse(decoded);
    } catch (e) {
      throw Exception('Groq API error: $e');
    }
  }

  Map<String, dynamic> _decodeResponseMap(String text) {
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (e) {
      final firstBrace = text.indexOf('{');
      final lastBrace = text.lastIndexOf('}');
      if (firstBrace >= 0 && lastBrace > firstBrace) {
        final sub = text.substring(firstBrace, lastBrace + 1);
        try {
          return jsonDecode(sub) as Map<String, dynamic>;
        } catch (_) {
          // fallthrough
        }
      }

      debugPrint('AICoachServiceGemini JSON parse error: $e');
      debugPrint(
          'AICoachServiceGemini raw response (first 500 chars): ${text.substring(0, text.length > 500 ? 500 : text.length)}');
      return _safeFallbackResponse();
    }
  }

  Map<String, dynamic> _normalizeResponse(Map<String, dynamic> raw) {
    final needMoreInfo = raw['need_more_info'] == true;
    final questions = _asStringList(raw['questions']);
    final safetyNotes = _asStringList(raw['safety_notes']);

    if (needMoreInfo) {
      return {
        'need_more_info': true,
        'questions': questions.isEmpty
            ? ['Could you share your skin type and top concern?']
            : questions.take(3).toList(),
        'safety_notes': safetyNotes.isEmpty
            ? [
                'Patch test new products and introduce one active at a time.',
              ]
            : safetyNotes,
      };
    }

    final recommendations = _asMap(raw['recommendations']);
    if (recommendations.isEmpty) {
      return _safeFallbackResponse();
    }

    final routine = _asMap(recommendations['routine']);
    final am = _normalizeRoutineSteps(routine['am']);
    final pm = _normalizeRoutineSteps(routine['pm']);

    return {
      'need_more_info': false,
      'questions': const <String>[],
      'recommendations': {
        'headline':
            (recommendations['headline'] as String?)?.trim().isNotEmpty == true
                ? recommendations['headline']
                : 'Your tailored routine',
        'why': _asStringList(recommendations['why']),
        'routine': {
          'am': am,
          'pm': pm,
        },
        'homeRemedies': _normalizeHomeRemedies(recommendations['homeRemedies']),
        'tipsAndAdjustments':
            _asStringList(recommendations['tipsAndAdjustments']),
        'journalTrack': _asStringList(recommendations['journalTrack']),
        'consultAdvice': _asStringList(recommendations['consultAdvice']),
        'cta': (recommendations['cta'] as String?)?.trim() ??
            'Start simple and monitor your skin for 2-4 weeks.',
      },
      'safety_notes': safetyNotes.isEmpty
          ? [
              'Patch test new products and introduce one active at a time.',
            ]
          : safetyNotes,
    };
  }

  List<Map<String, dynamic>> _normalizeRoutineSteps(dynamic value) {
    if (value is! List) {
      return const <Map<String, dynamic>>[];
    }

    return value.whereType<Map>().map((step) {
      final options = step['options'] is List
          ? (step['options'] as List)
              .whereType<Map>()
              .map((o) => {
                    'name': (o['name'] as String?)?.trim() ?? '',
                    'ingredientFocus':
                        (o['ingredientFocus'] as String?)?.trim() ?? '',
                    'priceTier': _normalizePriceTier(o['priceTier']),
                    'howToUse': (o['howToUse'] as String?)?.trim() ?? '',
                  })
              .toList()
          : <Map<String, dynamic>>[];

      return {
        'step': (step['step'] as String?)?.trim() ?? '',
        'guidance': (step['guidance'] as String?)?.trim() ?? '',
        'options': options,
      };
    }).toList();
  }

  List<Map<String, dynamic>> _normalizeHomeRemedies(dynamic value) {
    if (value is! List) {
      return const <Map<String, dynamic>>[];
    }

    return value.whereType<Map>().map((r) {
      return {
        'remedy': (r['remedy'] as String?)?.trim() ?? '',
        'howToUse': (r['howToUse'] as String?)?.trim() ?? '',
        'benefits': (r['benefits'] as String?)?.trim() ?? '',
        'caution': (r['caution'] as String?)?.trim() ?? '',
      };
    }).toList();
  }

  List<String> _asStringList(dynamic value) {
    if (value is! List) {
      return const <String>[];
    }

    return value
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return const <String, dynamic>{};
  }

  String _normalizePriceTier(dynamic value) {
    final tier = (value as String?)?.toLowerCase().trim();
    if (tier == 'low' || tier == 'mid' || tier == 'high') {
      return tier!;
    }
    return 'mid';
  }

  Map<String, dynamic> _safeFallbackResponse() {
    return {
      'need_more_info': true,
      'questions': ['Could you share your skin type and top concern?'],
      'safety_notes': [
        'Patch test new products and introduce one active at a time.',
      ],
    };
  }
}
