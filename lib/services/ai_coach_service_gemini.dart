import 'dart:convert';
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
    // If image is provided, add context about it
    String imageContext = '';
    if (imageBase64 != null && imageBase64.isNotEmpty) {
      imageContext =
          '\n\nNOTE: User has uploaded a skin photo. Please acknowledge this and ask them to describe what they see in the photo (visible concerns, texture, redness, dryness, etc.) to help you provide better recommendations.';
    }

    final userPrompt =
        '''USER CONTEXT (JSON):\n${jsonEncode(contextJson)}$imageContext\n\nEVALUATE CAREFULLY: Review the "userReportText", "conversation" history, and "profile" data. If you can identify the user's skin type OR primary concern plus at least 1-2 additional details (age, climate, budget, sensitivities, experience, goals), you have ENOUGH information to provide recommendations.\n\nReturn ONLY valid JSON per the required schema.\nIf critical information is truly missing (e.g., no skin type AND no concerns mentioned), set "need_more_info": true and include 1-3 short questions.\nIf sufficient, set "need_more_info": false and fill "recommendations".\n''';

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

      try {
        return jsonDecode(text) as Map<String, dynamic>;
      } catch (e) {
        // Try to extract valid JSON from the response
        final firstBrace = text.indexOf('{');
        final lastBrace = text.lastIndexOf('}');
        if (firstBrace >= 0 && lastBrace > firstBrace) {
          final sub = text.substring(firstBrace, lastBrace + 1);
          try {
            return jsonDecode(sub) as Map<String, dynamic>;
          } catch (_) {
            // JSON still invalid, return fallback
          }
        }
        // Log the error for debugging
        print('JSON Parse Error: $e');
        print(
            'Raw response (first 500 chars): ${text.substring(0, text.length > 500 ? 500 : text.length)}');
        return {
          'need_more_info': true,
          'questions': ['Could you share your skin type and top concern?'],
          'safety_notes': [
            'We will keep this simple and ingredient-first. Patch test new products.'
          ],
        };
      }
    } catch (e) {
      throw Exception('Groq API error: $e');
    }
  }
}
