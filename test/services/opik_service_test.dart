import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/services/opik_service.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class MockResponse extends Mock implements Response<dynamic> {}

void main() {
  group('OpikService', () {
    late OpikService service;
    late MockDio mockDio;

    setUp(() {
      mockDio = MockDio();

      // Register fallback values for Dio
      registerFallbackValue(RequestOptions(path: ''));

      service = OpikService(
        dio: mockDio,
        apiKey: 'test-api-key',
        workspaceName: 'test-workspace',
        projectName: 'test-project',
      );
    });

    group('isEnabled', () {
      test('returns true when API key is set', () {
        expect(service.isEnabled, isTrue);
      });

      test('returns false when API key is placeholder', () {
        final disabledService = OpikService(
          dio: mockDio,
          apiKey: 'PLACEHOLDER_OPIK_KEY',
          workspaceName: 'test',
          projectName: 'test',
        );

        expect(disabledService.isEnabled, isFalse);
      });

      test('returns false when API key is empty', () {
        final disabledService = OpikService(
          dio: mockDio,
          apiKey: '',
          workspaceName: 'test',
          projectName: 'test',
        );

        expect(disabledService.isEnabled, isFalse);
      });
    });

    group('logTrace', () {
      test('sends correct data to Opik API', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        final traceId = await service.logTrace(
          name: 'test_trace',
          input: {'prompt': 'hello'},
          output: 'world',
          durationMs: 100,
        );

        expect(traceId, isNotNull);
        expect(traceId, isNotEmpty);

        final captured = verify(() => mockDio.post(
              captureAny(),
              data: captureAny(named: 'data'),
            )).captured;

        expect(captured[0], equals('/traces'));

        final data = captured[1] as Map<String, dynamic>;
        expect(data['name'], equals('test_trace'));
        expect(data['project_name'], equals('test-project'));
        expect(data['input'], equals({'prompt': 'hello'}));
        expect(data['output'], equals({'result': 'world'}));
        expect(data['metadata']['duration_ms'], equals(100));
      });

      test('includes tags when provided', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        await service.logTrace(
          name: 'test',
          input: {},
          output: '',
          durationMs: 0,
          tags: ['tag1', 'tag2'],
        );

        final captured = verify(() => mockDio.post(
              any(),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured[0] as Map<String, dynamic>;
        expect(data['tags'], equals(['tag1', 'tag2']));
      });

      test('handles API errors gracefully', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenThrow(DioException(
              requestOptions: RequestOptions(path: ''),
              type: DioExceptionType.connectionError,
            ));

        // Should not throw
        final traceId = await service.logTrace(
          name: 'test',
          input: {},
          output: '',
          durationMs: 0,
        );

        expect(traceId, isNull);
      });

      test('returns null when disabled', () async {
        final disabledService = OpikService(
          dio: mockDio,
          apiKey: 'PLACEHOLDER_OPIK_KEY',
          workspaceName: 'test',
          projectName: 'test',
        );

        final traceId = await disabledService.logTrace(
          name: 'test',
          input: {},
          output: '',
          durationMs: 0,
        );

        expect(traceId, isNull);
        verifyNever(() => mockDio.post(any(), data: any(named: 'data')));
      });
    });

    group('logSpan', () {
      test('sends span data with trace reference', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        final spanId = await service.logSpan(
          traceId: 'trace-123',
          name: 'llm_call',
          type: 'llm',
          input: {'prompt': 'test'},
          output: 'response',
          durationMs: 50,
        );

        expect(spanId, isNotNull);

        final captured = verify(() => mockDio.post(
              captureAny(),
              data: captureAny(named: 'data'),
            )).captured;

        expect(captured[0], equals('/spans'));

        final data = captured[1] as Map<String, dynamic>;
        expect(data['trace_id'], equals('trace-123'));
        expect(data['name'], equals('llm_call'));
        expect(data['type'], equals('llm'));
      });

      test('includes parent span ID when provided', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        await service.logSpan(
          traceId: 'trace-123',
          name: 'nested_call',
          type: 'general',
          input: {},
          output: '',
          durationMs: 10,
          parentSpanId: 'parent-span-456',
        );

        final captured = verify(() => mockDio.post(
              any(),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured[0] as Map<String, dynamic>;
        expect(data['parent_span_id'], equals('parent-span-456'));
      });
    });

    group('logSentenceGeneration', () {
      test('logs with correct structure', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        await service.logSentenceGeneration(
          word: 'hola',
          language: 'Spanish',
          userLevel: 'beginner',
          sentences: ['¡Hola!', '¿Hola, cómo estás?'],
          durationMs: 500,
          model: 'gemini-2.5-flash',
        );

        final captured = verify(() => mockDio.post(
              any(),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured[0] as Map<String, dynamic>;
        expect(data['name'], equals('generate_sentences'));
        expect(data['input']['word'], equals('hola'));
        expect(data['output']['result']['sentences'], hasLength(2));
        expect(data['tags'], contains('Spanish'));
      });
    });

    group('logConversationTurn', () {
      test('logs voice chat turn with conversation ID', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        await service.logConversationTurn(
          conversationId: 'conv-123',
          userMessage: 'Hola, ¿cómo estás?',
          aiResponse: 'Estoy bien, gracias.',
          durationMs: 1200,
          languageCode: 'es',
        );

        final captured = verify(() => mockDio.post(
              any(),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured[0] as Map<String, dynamic>;
        expect(data['name'], equals('conversation_turn'));
        expect(data['input']['conversation_id'], equals('conv-123'));
        expect(data['metadata']['type'], equals('voice_chat'));
        expect(data['tags'], containsAll(['chat', 'voice', 'es']));
      });
    });

    group('logErrorExplanation', () {
      test('logs error correction with details', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        await service.logErrorExplanation(
          userInput: 'yo soy bueno',
          correctForm: 'yo estoy bien',
          explanation: 'Use "estar" for temporary states...',
          durationMs: 800,
          errorType: 'ser_vs_estar',
          languageCode: 'es',
        );

        final captured = verify(() => mockDio.post(
              any(),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured[0] as Map<String, dynamic>;
        expect(data['name'], equals('error_explanation'));
        expect(data['metadata']['error_type'], equals('ser_vs_estar'));
      });
    });

    group('logFeedback', () {
      test('sends feedback for trace evaluation', () async {
        when(() => mockDio.post(any(), data: any(named: 'data')))
            .thenAnswer((_) async => Response(
                  data: {'success': true},
                  statusCode: 200,
                  requestOptions: RequestOptions(path: ''),
                ));

        await service.logFeedback(
          traceId: 'trace-123',
          name: 'user_rating',
          value: 0.9,
          reason: 'Helpful explanation',
        );

        final captured = verify(() => mockDio.post(
              captureAny(),
              data: captureAny(named: 'data'),
            )).captured;

        expect(captured[0], equals('/traces/trace-123/feedback'));

        final data = captured[1] as Map<String, dynamic>;
        expect(data['name'], equals('user_rating'));
        expect(data['value'], equals(0.9));
        expect(data['reason'], equals('Helpful explanation'));
      });

      test('does nothing when disabled', () async {
        final disabledService = OpikService(
          dio: mockDio,
          apiKey: 'PLACEHOLDER_OPIK_KEY',
          workspaceName: 'test',
          projectName: 'test',
        );

        await disabledService.logFeedback(
          traceId: 'trace-123',
          name: 'rating',
          value: 1.0,
        );

        verifyNever(() => mockDio.post(any(), data: any(named: 'data')));
      });
    });
  });
}
