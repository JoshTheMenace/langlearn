import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/config.dart';
import '../core/constants.dart';
import 'opik_service.dart';

/// Custom exceptions for Gemini API errors.
class GeminiException implements Exception {
  final String message;
  final String? code;

  GeminiException(this.message, {this.code});

  @override
  String toString() => 'GeminiException: $message${code != null ? ' ($code)' : ''}';
}

class GeminiRateLimitException extends GeminiException {
  GeminiRateLimitException() : super('Rate limit exceeded. Please try again later.', code: 'RATE_LIMIT');
}

class GeminiQuotaExceededException extends GeminiException {
  GeminiQuotaExceededException() : super('API quota exceeded. Please try again later.', code: 'QUOTA_EXCEEDED');
}

class GeminiInvalidResponseException extends GeminiException {
  GeminiInvalidResponseException(String details) : super('Invalid API response: $details', code: 'INVALID_RESPONSE');
}

/// Response from the Interactions API.
class InteractionResponse {
  final String interactionId;
  final String text;
  final bool isComplete;
  final Map<String, dynamic>? metadata;

  InteractionResponse({
    required this.interactionId,
    required this.text,
    this.isComplete = true,
    this.metadata,
  });
}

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
/// Uses the new Interactions API for multi-turn conversations with
/// server-side state management via previous_interaction_id.
/// All calls are traced via OpikService for observability.
class GeminiService {
  final Dio _dio;
  final OpikService _opik;
  final String _apiKey;
  final String _model;
  final String _interactionsModel;

  static const _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// Whether the service is properly configured
  bool get isEnabled =>
      _apiKey != 'PLACEHOLDER_GEMINI_KEY' && _apiKey.isNotEmpty;

  GeminiService({
    required OpikService opikService,
    Dio? dio,
    String? apiKey,
    String model = 'gemini-2.5-flash-preview-05-20',
    String interactionsModel = 'gemini-2.5-flash',
  })  : _opik = opikService,
        _apiKey = apiKey ?? AppConfig.geminiApiKey,
        _model = model,
        _interactionsModel = interactionsModel,
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: _baseUrl,
              headers: {'Content-Type': 'application/json'},
              connectTimeout: const Duration(seconds: AppConstants.apiConnectTimeout),
              receiveTimeout: const Duration(seconds: AppConstants.apiReceiveTimeout),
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

  /// Create an interaction using the new Interactions API.
  ///
  /// This uses Google's unified Interactions API which supports:
  /// - Multi-turn conversations with server-side state management
  /// - Automatic context caching via previous_interaction_id
  /// - Reduced token usage for follow-up messages
  ///
  /// [input] The user's message or input content
  /// [previousInteractionId] Optional ID to continue a previous conversation
  /// [systemInstruction] Optional system prompt for the conversation
  /// [config] Optional generation configuration
  Future<InteractionResponse> createInteraction({
    required String input,
    String? previousInteractionId,
    String? systemInstruction,
    Map<String, dynamic>? config,
  }) async {
    if (!isEnabled) {
      return InteractionResponse(
        interactionId: 'disabled',
        text: 'AI is not available. Please check your API configuration.',
      );
    }

    final startTime = DateTime.now();

    try {
      final requestBody = <String, dynamic>{
        'model': 'models/$_interactionsModel',
        'input': input,
      };

      if (previousInteractionId != null && previousInteractionId != 'disabled') {
        requestBody['previous_interaction_id'] = previousInteractionId;
      }

      if (systemInstruction != null) {
        requestBody['config'] = {
          'system_instruction': systemInstruction,
          ...?config,
        };
      } else if (config != null) {
        requestBody['config'] = config;
      }

      final response = await _dio.post(
        '/interactions',
        queryParameters: {'key': _apiKey},
        data: requestBody,
      );

      final data = response.data as Map<String, dynamic>;

      // Extract interaction ID and response text
      final interactionId = data['id'] as String? ?? '';
      final outputText = _extractInteractionText(data);

      final durationMs = DateTime.now().difference(startTime).inMilliseconds;

      // Log to Opik
      await _opik.logTrace(
        name: 'interaction_create',
        input: {
          'user_input': input,
          'previous_id': previousInteractionId,
          'has_system_instruction': systemInstruction != null,
        },
        output: {'response': outputText, 'interaction_id': interactionId},
        durationMs: durationMs,
        model: _interactionsModel,
      );

      return InteractionResponse(
        interactionId: interactionId,
        text: outputText,
        metadata: data['metadata'] as Map<String, dynamic>?,
      );
    } on DioException catch (e) {
      return _handleInteractionError(e);
    } catch (e) {
      return InteractionResponse(
        interactionId: '',
        text: 'An error occurred: ${e.toString()}',
      );
    }
  }

  /// Extract text from Interactions API response.
  String _extractInteractionText(Map<String, dynamic> data) {
    // The response structure may vary - handle multiple possible formats
    if (data.containsKey('output')) {
      final output = data['output'];
      if (output is String) return output;
      if (output is Map) {
        // Check for text in output object
        if (output.containsKey('text')) return output['text'] as String;
        if (output.containsKey('content')) {
          final content = output['content'];
          if (content is String) return content;
          if (content is List && content.isNotEmpty) {
            final firstPart = content[0];
            if (firstPart is Map && firstPart.containsKey('text')) {
              return firstPart['text'] as String;
            }
          }
        }
      }
      if (output is List && output.isNotEmpty) {
        final firstOutput = output[0];
        if (firstOutput is Map && firstOutput.containsKey('text')) {
          return firstOutput['text'] as String;
        }
      }
    }

    // Fallback: check candidates (older format)
    if (data.containsKey('candidates')) {
      final candidates = data['candidates'] as List?;
      if (candidates != null && candidates.isNotEmpty) {
        final candidate = candidates[0] as Map<String, dynamic>;
        final content = candidate['content'] as Map<String, dynamic>?;
        if (content != null) {
          final parts = content['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            return parts[0]['text'] as String? ?? '';
          }
        }
      }
    }

    return 'Unable to parse response';
  }

  /// Handle errors from Interactions API.
  InteractionResponse _handleInteractionError(DioException e) {
    String errorMessage;

    if (e.response?.statusCode == 429) {
      errorMessage = 'Rate limit exceeded. Please try again in a moment.';
    } else if (e.response?.statusCode == 403) {
      errorMessage = 'Access forbidden. Please check your API key.';
    } else if (e.type == DioExceptionType.connectionTimeout ||
               e.type == DioExceptionType.receiveTimeout) {
      errorMessage = 'Request timed out. Please try again.';
    } else if (e.type == DioExceptionType.connectionError) {
      errorMessage = 'Network error. Please check your connection.';
    } else {
      errorMessage = 'An error occurred: ${e.message ?? 'Unknown error'}';
    }

    return InteractionResponse(
      interactionId: '',
      text: errorMessage,
    );
  }

  /// Chat with the AI tutor using the Interactions API.
  ///
  /// This method uses server-side conversation state management,
  /// reducing token usage and improving response times for multi-turn
  /// conversations.
  Future<InteractionResponse> chatWithInteractions({
    required String message,
    required String targetLanguage,
    required String userLevel,
    String? previousInteractionId,
    String? customSystemPrompt,
  }) async {
    final systemPrompt = customSystemPrompt ?? '''
You are a friendly and patient language tutor helping someone learn $targetLanguage.
The student's level is: $userLevel

Guidelines:
- Respond primarily in $targetLanguage, using simple language appropriate for their level
- Gently correct any mistakes the student makes
- Be encouraging and supportive
- If they seem confused, you can briefly explain in English
- Keep responses conversational and natural
- Provide example sentences when teaching new words
''';

    return createInteraction(
      input: message,
      previousInteractionId: previousInteractionId,
      systemInstruction: previousInteractionId == null ? systemPrompt : null,
    );
  }

  /// Generate content using Gemini API.
  Future<String> _generateContent(String prompt) async {
    try {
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

      final data = response.data;
      if (data == null) {
        throw GeminiInvalidResponseException('Empty response body');
      }

      final dataMap = data as Map<String, dynamic>;

      // Check for API-level errors in response
      if (dataMap.containsKey('error')) {
        final error = dataMap['error'] as Map<String, dynamic>;
        final code = error['code'] as int?;
        final message = error['message'] as String? ?? 'Unknown error';

        if (code == 429) {
          throw GeminiRateLimitException();
        } else if (code == 403 && message.contains('quota')) {
          throw GeminiQuotaExceededException();
        } else {
          throw GeminiException(message, code: code?.toString());
        }
      }

      final candidates = dataMap['candidates'] as List?;

      if (candidates == null || candidates.isEmpty) {
        // Check for blocked content
        final promptFeedback = dataMap['promptFeedback'] as Map<String, dynamic>?;
        if (promptFeedback != null) {
          final blockReason = promptFeedback['blockReason'] as String?;
          if (blockReason != null) {
            throw GeminiException('Content blocked: $blockReason', code: 'BLOCKED');
          }
        }
        throw GeminiInvalidResponseException('No candidates in response');
      }

      final candidate = candidates[0] as Map<String, dynamic>;

      // Check for finish reason issues
      final finishReason = candidate['finishReason'] as String?;
      if (finishReason == 'SAFETY') {
        throw GeminiException('Response blocked due to safety filters', code: 'SAFETY');
      }

      final content = candidate['content'] as Map<String, dynamic>?;
      if (content == null) {
        throw GeminiInvalidResponseException('No content in candidate');
      }

      final parts = content['parts'] as List?;
      if (parts == null || parts.isEmpty) {
        throw GeminiInvalidResponseException('No parts in content');
      }

      final text = parts[0]['text'] as String?;
      if (text == null || text.isEmpty) {
        throw GeminiInvalidResponseException('Empty text in response');
      }

      return text.trim();
    } on DioException catch (e) {
      // Handle HTTP-level errors
      if (e.response?.statusCode == 429) {
        throw GeminiRateLimitException();
      } else if (e.response?.statusCode == 403) {
        final data = e.response?.data;
        if (data is Map && data['error']?['message']?.toString().contains('quota') == true) {
          throw GeminiQuotaExceededException();
        }
        throw GeminiException('Access forbidden: ${e.message}', code: '403');
      } else if (e.type == DioExceptionType.connectionTimeout ||
                 e.type == DioExceptionType.receiveTimeout) {
        throw GeminiException('Request timed out. Please try again.', code: 'TIMEOUT');
      } else if (e.type == DioExceptionType.connectionError) {
        throw GeminiException('Network error. Please check your connection.', code: 'NETWORK');
      }
      throw GeminiException(e.message ?? 'Unknown network error', code: e.response?.statusCode?.toString());
    }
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
