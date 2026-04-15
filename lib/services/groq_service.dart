import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:myskinapp/core/secrets.dart';

/// Service wrapper for Groq API (free, fast alternative to Gemini).
/// Uses OpenAI-compatible API with Llama 3, Gemma 2, etc.
/// Get your free API key at: https://console.groq.com/keys
class GroqService {
  final String apiKey;
  final String model;

  /// Create a Groq service instance.
  ///
  /// Available models (closest to Gemini):
  /// - `llama-3.3-70b-versatile` (default) - Fast & smart, similar to Gemini 1.5 Flash
  /// - `llama-3.2-90b-vision-preview` - Vision model for image analysis
  /// - `llama-3.1-70b-versatile` - Strong alternative
  /// - `mixtral-8x7b-32768` - Fast + strong alternative
  GroqService({
    String? apiKey,
    this.model = 'llama-3.3-70b-versatile',
  }) : apiKey = apiKey ?? Secrets.groqApiKey;

  /// Generate text from a simple prompt.
  Future<String> generateText(String prompt) async {
    final url = Uri.parse('https://api.groq.com/openai/v1/chat/completions');

    try {
      final response = await http
          .post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          'model': model,
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
          'temperature': 0.0,
          'max_tokens': 1024,
        }),
      )
          .timeout(
        Duration(seconds: 60),
        onTimeout: () {
          throw Exception(
            'Request timed out after 60 seconds. Please check your internet connection.',
          );
        },
      );

      if (response.statusCode == 429) {
        throw Exception(
          'Rate limit exceeded. Please wait a few minutes and try again.',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Groq API error (${response.statusCode}): ${response.body}',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final content = data['choices'][0]['message']['content'] as String?;

      return content ?? '';
    } catch (e) {
      throw Exception('Groq API error: $e');
    }
  }

  /// Generate text with system and user messages.
  Future<String> generateTextWithSystem({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.0,
    int maxTokens = 1024,
  }) async {
    final url = Uri.parse('https://api.groq.com/openai/v1/chat/completions');

    try {
      final response = await http
          .post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          'model': model,
          'messages': [
            {'role': 'system', 'content': systemPrompt},
            {'role': 'user', 'content': userPrompt},
          ],
          'temperature': temperature,
          'max_tokens': maxTokens,
        }),
      )
          .timeout(
        Duration(seconds: 60),
        onTimeout: () {
          throw Exception(
            'Request timed out after 60 seconds. Please check your internet connection.',
          );
        },
      );

      if (response.statusCode == 429) {
        throw Exception(
          'Rate limit exceeded. Please wait a few minutes and try again.',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Groq API error (${response.statusCode}): ${response.body}',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final content = data['choices'][0]['message']['content'] as String?;

      return content ?? '';
    } catch (e) {
      throw Exception('Groq API error: $e');
    }
  }

  /// Generate text with image analysis (vision model).
  ///
  /// [imageBase64] should be base64-encoded image data (without data:image prefix)
  /// [prompt] is the text prompt describing what to analyze
  Future<String> generateTextWithImage({
    required String imageBase64,
    required String prompt,
    String? systemPrompt,
    double temperature = 0.0,
    int maxTokens = 1024,
  }) async {
    final url = Uri.parse('https://api.groq.com/openai/v1/chat/completions');

    final messages = <Map<String, dynamic>>[];

    if (systemPrompt != null) {
      messages.add({'role': 'system', 'content': systemPrompt});
    }

    messages.add({
      'role': 'user',
      'content': [
        {'type': 'text', 'text': prompt},
        {
          'type': 'image_url',
          'image_url': {
            'url': 'data:image/jpeg;base64,$imageBase64',
          },
        },
      ],
    });

    try {
      final response = await http
          .post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          'model':
              'llama-3.2-11b-vision-preview', // Vision model (90b was decommissioned)
          'messages': messages,
          'temperature': temperature,
          'max_tokens': maxTokens,
        }),
      )
          .timeout(
        Duration(seconds: 90),
        onTimeout: () {
          throw Exception(
            'Request timed out after 90 seconds. The Groq vision API may be overloaded or your internet connection is slow.',
          );
        },
      );

      if (response.statusCode == 429) {
        throw Exception(
          'Rate limit exceeded. You have used too many Groq API requests. Please wait a few minutes and try again.',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Groq API error (${response.statusCode}): ${response.body}',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final content = data['choices'][0]['message']['content'] as String?;

      return content ?? '';
    } catch (e) {
      throw Exception('Groq Vision API error: $e');
    }
  }
}
