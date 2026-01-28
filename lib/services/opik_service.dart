import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../core/config.dart';

/// Service for logging LLM traces to Comet Opik.
///
/// All AI/LLM interactions are traced for observability,
/// including inputs, outputs, latency, and metadata.
class OpikService {
  final Dio _dio;
  final String _apiKey;
  final String _workspaceName;
  final String _projectName;
  final _uuid = const Uuid();

  /// Whether logging is enabled (false if no valid API key)
  bool get isEnabled => _apiKey.isNotEmpty;

  OpikService({
    Dio? dio,
    String? apiKey,
    String? workspaceName,
    String? projectName,
  })  : _apiKey = apiKey ?? AppConfig.opikApiKey,
        _workspaceName = workspaceName ?? AppConfig.opikWorkspace,
        _projectName = projectName ?? AppConfig.opikProject,
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.opikBaseUrl,
              headers: {
                'Authorization': apiKey ?? AppConfig.opikApiKey,
                'Content-Type': 'application/json',
                'Comet-Workspace': workspaceName ?? AppConfig.opikWorkspace,
              },
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30),
            ));

  /// Log a generic trace for an LLM operation.
  Future<String?> logTrace({
    required String name,
    required Map<String, dynamic> input,
    required dynamic output,
    required int durationMs,
    Map<String, dynamic>? metadata,
    String? parentTraceId,
    List<String>? tags,
    String? model,
  }) async {
    if (!isEnabled) {
      _logLocal('Opik disabled - trace: $name');
      return null;
    }

    final traceId = _uuid.v7();
    final now = DateTime.now().toUtc();
    final startTime = now.subtract(Duration(milliseconds: durationMs));

    try {
      await _dio.post('/traces', data: {
        'id': traceId,
        'name': name,
        'project_name': _projectName,
        'start_time': startTime.toIso8601String(),
        'end_time': now.toIso8601String(),
        'input': input,
        'output': {'result': output},
        'metadata': {
          'duration_ms': durationMs,
          'workspace': _workspaceName,
          if (model != null) 'model': model,
          ...?metadata,
        },
        if (tags != null) 'tags': tags,
      });

      return traceId;
    } catch (e) {
      _logLocal('Opik trace failed: $e');
      return null;
    }
  }

  /// Log a span within an existing trace.
  Future<String?> logSpan({
    required String traceId,
    required String name,
    required String type,
    required Map<String, dynamic> input,
    required dynamic output,
    required int durationMs,
    String? parentSpanId,
    Map<String, dynamic>? metadata,
  }) async {
    if (!isEnabled) return null;

    final spanId = _uuid.v7();
    final now = DateTime.now().toUtc();
    final startTime = now.subtract(Duration(milliseconds: durationMs));

    try {
      await _dio.post('/spans', data: {
        'id': spanId,
        'trace_id': traceId,
        'name': name,
        'type': type,
        'start_time': startTime.toIso8601String(),
        'end_time': now.toIso8601String(),
        'input': input,
        'output': {'result': output},
        if (parentSpanId != null) 'parent_span_id': parentSpanId,
        'metadata': {
          'duration_ms': durationMs,
          ...?metadata,
        },
      });

      return spanId;
    } catch (e) {
      _logLocal('Opik span failed: $e');
      return null;
    }
  }

  /// Log a sentence generation request.
  Future<String?> logSentenceGeneration({
    required String word,
    required String language,
    required String userLevel,
    required List<String> sentences,
    required int durationMs,
    String? model,
  }) async {
    return logTrace(
      name: 'generate_sentences',
      input: {
        'word': word,
        'language': language,
        'user_level': userLevel,
      },
      output: {
        'sentences': sentences,
        'count': sentences.length,
      },
      durationMs: durationMs,
      metadata: {
        'type': 'content_generation',
        if (model != null) 'model': model,
      },
      tags: ['generation', 'sentences', language],
    );
  }

  /// Log a conversation turn in voice chat.
  Future<String?> logConversationTurn({
    required String conversationId,
    required String userMessage,
    required String aiResponse,
    required int durationMs,
    String? languageCode,
    String? model,
  }) async {
    return logTrace(
      name: 'conversation_turn',
      input: {
        'conversation_id': conversationId,
        'user_message': userMessage,
        'language': languageCode,
      },
      output: {
        'ai_response': aiResponse,
      },
      durationMs: durationMs,
      metadata: {
        'type': 'voice_chat',
        'conversation_id': conversationId,
        if (model != null) 'model': model,
      },
      tags: ['chat', 'voice', if (languageCode != null) languageCode],
    );
  }

  /// Log an error explanation request.
  Future<String?> logErrorExplanation({
    required String userInput,
    required String correctForm,
    required String explanation,
    required int durationMs,
    String? errorType,
    String? languageCode,
  }) async {
    return logTrace(
      name: 'error_explanation',
      input: {
        'user_input': userInput,
        'correct_form': correctForm,
      },
      output: {
        'explanation': explanation,
      },
      durationMs: durationMs,
      metadata: {
        'type': 'error_correction',
        if (errorType != null) 'error_type': errorType,
        if (languageCode != null) 'language': languageCode,
      },
      tags: ['explanation', 'correction', if (languageCode != null) languageCode],
    );
  }

  /// Log a vocabulary lookup or generation.
  Future<String?> logVocabularyOperation({
    required String operation,
    required String languageCode,
    required int itemCount,
    required int durationMs,
    Map<String, dynamic>? details,
  }) async {
    return logTrace(
      name: 'vocabulary_$operation',
      input: {
        'language': languageCode,
        'operation': operation,
      },
      output: {
        'item_count': itemCount,
        ...?details,
      },
      durationMs: durationMs,
      metadata: {
        'type': 'vocabulary',
      },
      tags: ['vocabulary', operation, languageCode],
    );
  }

  /// Log feedback/rating for a trace (for evaluation).
  Future<void> logFeedback({
    required String traceId,
    required String name,
    required double value,
    String? reason,
  }) async {
    if (!isEnabled) return;

    try {
      await _dio.post('/traces/$traceId/feedback', data: {
        'name': name,
        'value': value,
        if (reason != null) 'reason': reason,
      });
    } catch (e) {
      _logLocal('Opik feedback failed: $e');
    }
  }

  /// Local logging fallback when Opik is disabled.
  void _logLocal(String message) {
    if (AppConfig.isDebug) {
      // ignore: avoid_print
      print('[Opik] $message');
    }
  }
}
