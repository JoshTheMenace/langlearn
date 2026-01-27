import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/config.dart';
import 'opik_service.dart';

/// Response from sentence generation.
class SentenceGenerationResult {
  final List<String> sentences;
  final String? error;

  SentenceGenerationResult({required this.sentences, this.error});

  bool get isSuccess => error == null;
}

/// Response from error explanation.
class ErrorExplanation {
  final String explanation;
  final String? rule;
  final String? tip;
  final String? error;

  ErrorExplanation({
    required this.explanation,
    this.rule,
    this.tip,
    this.error,
  });

  bool get isSuccess => error == null;

  factory ErrorExplanation.fromJson(Map<String, dynamic> json) {
    return ErrorExplanation(
      explanation: json['explanation'] as String? ?? '',
      rule: json['rule'] as String?,
      tip: json['tip'] as String?,
    );
  }

  factory ErrorExplanation.error(String message) {
    return ErrorExplanation(
      explanation: '',
      error: message,
    );
  }
}

/// Response from tutor chat.
class TutorResponse {
  final String message;
  final String? correction;
  final String? encouragement;
  final String? error;

  TutorResponse({
    required this.message,
    this.correction,
    this.encouragement,
    this.error,
  });

  bool get isSuccess => error == null;
}

/// Service for Gemini AI interactions.
///
/// Handles text generation, conversation, and error explanations.
/// All calls are traced via OpikService for observability.
class GeminiService {
  final Dio _dio;
  final OpikService _opik;
  final String _apiKey;
  final String _model;

  static const _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// Whether the service is properly configured
  bool get isEnabled =>
      _apiKey != 'PLACEHOLDER_GEMINI_KEY' && _apiKey.isNotEmpty;

  GeminiService({
    required OpikService opikService,
    Dio? dio,
    String? apiKey,
    String model = 'gemini-2.5-flash-preview-05-20',
  })  : _opik = opikService,
        _apiKey = apiKey ?? AppConfig.geminiApiKey,
        _model = model,
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: _baseUrl,
              headers: {'Content-Type': 'application/json'},
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 60),
            ));

  /// Generate example sentences for a vocabulary word.
  Future<SentenceGenerationResult> generateSentences({
    required String word,
    required String targetLanguage,
    required String userLevel,
    List<String>? knownVocab,
    int count = 3,
  }) async {
    if (!isEnabled) {
      return SentenceGenerationResult(
        sentences: _getFallbackSentences(word, targetLanguage),
        error: null,
      );
    }

    final startTime = DateTime.now();

    final prompt = '''
Generate exactly $count simple, natural sentences in $targetLanguage using the word "$word".

Requirements:
- User's proficiency level: $userLevel
- Each sentence should demonstrate a different usage or context
- Sentences should be appropriate for language learners
${knownVocab != null && knownVocab.isNotEmpty ? '- Try to use vocabulary from this list when possible: ${knownVocab.take(20).join(', ')}' : ''}

Return ONLY a JSON array of strings, no explanation. Example format:
["sentence 1", "sentence 2", "sentence 3"]
''';

    try {
      final response = await _generateContent(prompt);
      final sentences = _parseSentenceResponse(response);

      final durationMs = DateTime.now().difference(startTime).inMilliseconds;

      // Log to Opik
      await _opik.logSentenceGeneration(
        word: word,
        language: targetLanguage,
        userLevel: userLevel,
        sentences: sentences,
        durationMs: durationMs,
        model: _model,
      );

      return SentenceGenerationResult(sentences: sentences);
    } catch (e) {
      return SentenceGenerationResult(
        sentences: _getFallbackSentences(word, targetLanguage),
        error: e.toString(),
      );
    }
  }

  /// Get an explanation for a user's mistake.
  Future<ErrorExplanation> explainError({
    required String userInput,
    required String correctForm,
    required String targetLanguage,
    String? errorType,
  }) async {
    if (!isEnabled) {
      return ErrorExplanation(
        explanation:
            'The correct form is "$correctForm". Practice makes perfect!',
      );
    }

    final startTime = DateTime.now();

    final prompt = '''
The user is learning $targetLanguage and made a mistake.

User wrote: "$userInput"
Correct form: "$correctForm"
${errorType != null ? 'Error type: $errorType' : ''}

Provide a clear, encouraging explanation for a language learner. Be concise but helpful.

Return as JSON with these fields:
{
  "explanation": "Brief explanation of what was wrong",
  "rule": "The grammar/vocabulary rule that applies",
  "tip": "A memorable tip to avoid this mistake"
}
''';

    try {
      final response = await _generateContent(prompt);
      final json = _parseJsonResponse(response);
      final explanation = ErrorExplanation.fromJson(json);

      final durationMs = DateTime.now().difference(startTime).inMilliseconds;

      await _opik.logErrorExplanation(
        userInput: userInput,
        correctForm: correctForm,
        explanation: explanation.explanation,
        durationMs: durationMs,
        errorType: errorType,
        languageCode: targetLanguage,
      );

      return explanation;
    } catch (e) {
      return ErrorExplanation.error(e.toString());
    }
  }

  /// Chat with the AI tutor.
  Future<TutorResponse> chat({
    required String message,
    required String targetLanguage,
    required String userLevel,
    List<Map<String, String>>? conversationHistory,
    String? systemPrompt,
  }) async {
    if (!isEnabled) {
      return TutorResponse(
        message: 'AI tutor is not available. Please check your API configuration.',
        error: 'Service not configured',
      );
    }

    final startTime = DateTime.now();

    final defaultSystemPrompt = '''
You are a friendly and patient language tutor helping someone learn $targetLanguage.
The student's level is: $userLevel

Guidelines:
- Respond primarily in $targetLanguage, using simple language appropriate for their level
- Gently correct any mistakes the student makes
- Be encouraging and supportive
- If they seem confused, you can briefly explain in English
- Keep responses conversational and natural
''';

    final fullPrompt = '''
${systemPrompt ?? defaultSystemPrompt}

${conversationHistory != null ? 'Previous conversation:\n${_formatHistory(conversationHistory)}\n' : ''}

Student says: "$message"

Respond naturally as a tutor. If there are mistakes, correct them kindly.
''';

    try {
      final response = await _generateContent(fullPrompt);

      final durationMs = DateTime.now().difference(startTime).inMilliseconds;

      await _opik.logConversationTurn(
        conversationId:
            'chat_${DateTime.now().millisecondsSinceEpoch}', // Simple ID
        userMessage: message,
        aiResponse: response,
        durationMs: durationMs,
        languageCode: targetLanguage,
        model: _model,
      );

      return TutorResponse(message: response);
    } catch (e) {
      return TutorResponse(
        message: 'Sorry, I had trouble responding. Please try again.',
        error: e.toString(),
      );
    }
  }

  /// Generate content using Gemini API.
  Future<String> _generateContent(String prompt) async {
    final response = await _dio.post(
      '/models/$_model:generateContent',
      queryParameters: {'key': _apiKey},
      data: {
        'contents': [
          {
            'parts': [
              {'text': prompt}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.7,
          'maxOutputTokens': 1024,
        },
      },
    );

    final data = response.data as Map<String, dynamic>;
    final candidates = data['candidates'] as List?;

    if (candidates == null || candidates.isEmpty) {
      throw Exception('No response generated');
    }

    final content = candidates[0]['content'] as Map<String, dynamic>;
    final parts = content['parts'] as List;
    final text = parts[0]['text'] as String;

    return text.trim();
  }

  /// Parse sentence array from response.
  List<String> _parseSentenceResponse(String response) {
    try {
      // Try to extract JSON array from response
      final jsonMatch = RegExp(r'\[[\s\S]*\]').firstMatch(response);
      if (jsonMatch != null) {
        final jsonStr = jsonMatch.group(0)!;
        final decoded = jsonDecode(jsonStr) as List;
        return decoded.cast<String>();
      }

      // Fallback: split by newlines if not valid JSON
      return response
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .take(3)
          .toList();
    } catch (e) {
      return [response];
    }
  }

  /// Parse JSON object from response.
  Map<String, dynamic> _parseJsonResponse(String response) {
    try {
      // Try to extract JSON object from response
      final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(response);
      if (jsonMatch != null) {
        final jsonStr = jsonMatch.group(0)!;
        return jsonDecode(jsonStr) as Map<String, dynamic>;
      }

      return {'explanation': response};
    } catch (e) {
      return {'explanation': response};
    }
  }

  /// Format conversation history for prompt.
  String _formatHistory(List<Map<String, String>> history) {
    return history.map((turn) {
      final role = turn['role'] ?? 'user';
      final content = turn['content'] ?? '';
      return '$role: $content';
    }).join('\n');
  }

  /// Fallback sentences when API is unavailable.
  List<String> _getFallbackSentences(String word, String language) {
    return [
      'Example sentence with "$word" in $language.',
      'Another example using "$word".',
      'Practice using "$word" in context.',
    ];
  }
}
