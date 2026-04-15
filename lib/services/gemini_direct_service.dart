import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:myskinapp/core/secrets.dart';

/// Service wrapper for Google Generative AI SDK.
/// Uses the Gemini API key from secrets.
class GeminiDirectService {
  late final GenerativeModel _model;

  GeminiDirectService({String modelName = 'gemini-1.5-flash-latest'}) {
    _model = GenerativeModel(
      model: modelName,
      apiKey: Secrets.geminiApiKey,
    );
  }

  /// Generate content from a list of message parts.
  /// Returns the response text.
  Future<String> generateContent(List<Content> contents) async {
    try {
      final response = await _model.generateContent(contents);
      return response.text ?? '';
    } catch (e) {
      throw Exception('Gemini API error: $e');
    }
  }

  /// Generate content from a simple text prompt.
  Future<String> generateFromText(String prompt) async {
    try {
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? '';
    } catch (e) {
      throw Exception('Gemini API error: $e');
    }
  }
}
