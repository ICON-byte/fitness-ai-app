import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart'; // added to handle Timestamp

class GroqService {
  static const String _baseUrl =
      'https://api.groq.com/openai/v1/chat/completions';
  static const String _apiKey = String.fromEnvironment('GROQ_API_KEY', defaultValue: '');
  static const String _model = 'llama-3.1-8b-instant';
  static const Duration _timeout = Duration(seconds: 30);

  static Future<String> generateWorkoutPlan(
    Map<String, dynamic> userProfile,
  ) async {
    return _generate(
      'You are a professional fitness coach. Create a detailed, personalized weekly workout plan based on the user\'s profile. Include specific exercises, sets, reps, rest days, and motivational tips. Format clearly with days as headings.',
      userProfile,
    );
  }

  static Future<String> generateMealPlan(
    Map<String, dynamic> userProfile,
  ) async {
    return _generate(
      'You are a certified nutritionist. Create a detailed, personalized daily meal plan based on the user\'s profile. Include breakfast, lunch, dinner, and snacks with portion guidance. Consider dietary preferences and fitness goals.',
      userProfile,
    );
  }

  static Future<String> generateFitnessInsight(
    Map<String, dynamic> data,
  ) async {
    return _generate(
      'You are an AI fitness coach. Based on the user\'s profile, today\'s stats, and streak, provide a short, encouraging, and actionable fitness insight (2-3 sentences). Focus on one key piece of advice.',
      data,
    );
  }

  static Future<String> chat(
    String message,
    List<Map<String, String>> history,
  ) async {
    _validateApiKey();

    final messages = [
      ...history,
      {'role': 'user', 'content': message},
    ];

    try {
      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: {
              'Authorization': 'Bearer $_apiKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'model': _model,
              'messages': messages,
            }),
          )
          .timeout(_timeout);

      _checkResponseStatus(response);

      final data = jsonDecode(response.body);
      return _extractContent(data);
    } on http.ClientException catch (e) {
      throw Exception('Network error: Unable to reach Groq API. Check your internet connection. ($e)');
    } on FormatException catch (e) {
      throw Exception('Invalid response format from Groq API: $e');
    } catch (e) {
      throw Exception('Unexpected error during chat: $e');
    }
  }

  static Future<String> _generate(
    String prompt,
    Map<String, dynamic> data,
  ) async {
    _validateApiKey();

    // Convert Firestore Timestamps (and DateTimes) to strings
    final cleanData = _cleanMapForJson(data);

    try {
      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: {
              'Authorization': 'Bearer $_apiKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'model': _model,
              'messages': [
                {'role': 'system', 'content': prompt},
                {'role': 'user', 'content': jsonEncode(cleanData)},
              ],
            }),
          )
          .timeout(_timeout);

      _checkResponseStatus(response);

      final result = jsonDecode(response.body);
      return _extractContent(result);
    } on http.ClientException catch (e) {
      throw Exception('Network error: Failed to connect to Groq API. Please check your connection. ($e)');
    } on FormatException catch (e) {
      throw Exception('Invalid response from Groq API: $e');
    } catch (e) {
      throw Exception('Failed to generate AI response: $e');
    }
  }

  // ------------------------------------------------------------------
  // Helper: Recursively convert Timestamp/DateTime to ISO string
  // ------------------------------------------------------------------
  static dynamic _cleanForJson(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    } else if (value is DateTime) {
      return value.toIso8601String();
    } else if (value is Map<String, dynamic>) {
      return _cleanMapForJson(value);
    } else if (value is List) {
      return value.map((e) => _cleanForJson(e)).toList();
    } else {
      return value;
    }
  }

  static Map<String, dynamic> _cleanMapForJson(Map<String, dynamic> map) {
    final result = <String, dynamic>{};
    for (final entry in map.entries) {
      result[entry.key] = _cleanForJson(entry.value);
    }
    return result;
  }

  // ------------------------------------------------------------------
  // Helper: Validate API key
  // ------------------------------------------------------------------
  static void _validateApiKey() {
    if (_apiKey.isEmpty) {
      throw Exception(
        'GROQ_API_KEY not set. Please provide it using --dart-define=GROQ_API_KEY=your_key',
      );
    }
  }

  // Helper: Check HTTP status code
  static void _checkResponseStatus(http.Response response) {
    if (response.statusCode == 401) {
      throw Exception('Authentication failed: Invalid or missing Groq API key.');
    } else if (response.statusCode == 429) {
      throw Exception('Rate limit exceeded. Please try again later.');
    } else if (response.statusCode >= 500) {
      throw Exception('Groq API server error. Please try again later.');
    } else if (response.statusCode != 200) {
      throw Exception('Groq API error (${response.statusCode}): ${response.body}');
    }
  }

  // Helper: Extract message content from API response
  static String _extractContent(Map<String, dynamic> data) {
    try {
      return data['choices'][0]['message']['content'] as String;
    } catch (e) {
      throw Exception('Failed to parse AI response: Unexpected JSON structure.');
    }
  }
}