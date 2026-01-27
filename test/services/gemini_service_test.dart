import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/services/gemini_service.dart';
import 'package:langlearn/services/opik_service.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class MockOpikService extends Mock implements OpikService {}

void main() {
  group('GeminiService', () {
    late GeminiService service;
    late MockDio mockDio;
    late MockOpikService mockOpik;

    setUp(() {
      mockDio = MockDio();
      mockOpik = MockOpikService();

      registerFallbackValue(RequestOptions(path: ''));

      // Mock Opik to always succeed
      when(() => mockOpik.logSentenceGeneration(
            word: any(named: 'word'),
            language: any(named: 'language'),
            userLevel: any(named: 'userLevel'),
            sentences: any(named: 'sentences'),
            durationMs: any(named: 'durationMs'),
            model: any(named: 'model'),
          )).thenAnswer((_) async => 'trace-id');

      when(() => mockOpik.logConversationTurn(
            conversationId: any(named: 'conversationId'),
            userMessage: any(named: 'userMessage'),
            aiResponse: any(named: 'aiResponse'),
            durationMs: any(named: 'durationMs'),
            languageCode: any(named: 'languageCode'),
            model: any(named: 'model'),
          )).thenAnswer((_) async => 'trace-id');

      when(() => mockOpik.logErrorExplanation(
            userInput: any(named: 'userInput'),
            correctForm: any(named: 'correctForm'),
            explanation: any(named: 'explanation'),
            durationMs: any(named: 'durationMs'),
            errorType: any(named: 'errorType'),
            languageCode: any(named: 'languageCode'),
          )).thenAnswer((_) async => 'trace-id');

      service = GeminiService(
        opikService: mockOpik,
        dio: mockDio,
        apiKey: 'test-api-key',
      );
    });

    group('isEnabled', () {
      test('returns true when API key is set', () {
        expect(service.isEnabled, isTrue);
      });

      test('returns false when API key is placeholder', () {
        final disabledService = GeminiService(
          opikService: mockOpik,
          dio: mockDio,
          apiKey: 'PLACEHOLDER_GEMINI_KEY',
        );

        expect(disabledService.isEnabled, isFalse);
      });
    });

    group('generateSentences', () {
      test('returns sentences on successful API call', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '["Hola amigo", "¿Hola, qué tal?", "Hola mundo"]'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        final result = await service.generateSentences(
          word: 'hola',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        expect(result.isSuccess, isTrue);
        expect(result.sentences, hasLength(3));
        expect(result.sentences[0], equals('Hola amigo'));
      });

      test('logs to Opik on successful generation', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '["Sentence 1", "Sentence 2"]'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        await service.generateSentences(
          word: 'test',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        verify(() => mockOpik.logSentenceGeneration(
              word: 'test',
              language: 'Spanish',
              userLevel: 'beginner',
              sentences: any(named: 'sentences'),
              durationMs: any(named: 'durationMs'),
              model: any(named: 'model'),
            )).called(1);
      });

      test('returns fallback sentences when disabled', () async {
        final disabledService = GeminiService(
          opikService: mockOpik,
          dio: mockDio,
          apiKey: 'PLACEHOLDER_GEMINI_KEY',
        );

        final result = await disabledService.generateSentences(
          word: 'hola',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        expect(result.isSuccess, isTrue);
        expect(result.sentences, isNotEmpty);
        verifyNever(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            ));
      });

      test('handles API errors gracefully', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenThrow(DioException(
          requestOptions: RequestOptions(path: ''),
          type: DioExceptionType.connectionError,
        ));

        final result = await service.generateSentences(
          word: 'hola',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        // Should return fallback sentences with error
        expect(result.sentences, isNotEmpty);
        expect(result.error, isNotNull);
      });

      test('includes known vocab in prompt when provided', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: captureAny(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '["Test sentence"]'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        await service.generateSentences(
          word: 'casa',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
          knownVocab: ['hola', 'adiós', 'gracias'],
        );

        final captured = verify(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured.last as Map<String, dynamic>;
        final prompt =
            data['contents'][0]['parts'][0]['text'] as String;
        expect(prompt, contains('hola'));
      });
    });

    group('explainError', () {
      test('returns explanation on successful API call', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {
                          'text': '''
{
  "explanation": "You used 'ser' instead of 'estar'",
  "rule": "Use 'estar' for temporary states",
  "tip": "Think: how you feel or where you are = estar"
}
'''
                        }
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        final result = await service.explainError(
          userInput: 'yo soy cansado',
          correctForm: 'yo estoy cansado',
          targetLanguage: 'Spanish',
        );

        expect(result.isSuccess, isTrue);
        expect(result.explanation, contains('ser'));
        expect(result.rule, contains('estar'));
        expect(result.tip, isNotNull);
      });

      test('logs to Opik on successful explanation', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '{"explanation": "Test explanation"}'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        await service.explainError(
          userInput: 'input',
          correctForm: 'correct',
          targetLanguage: 'Spanish',
          errorType: 'grammar',
        );

        verify(() => mockOpik.logErrorExplanation(
              userInput: 'input',
              correctForm: 'correct',
              explanation: any(named: 'explanation'),
              durationMs: any(named: 'durationMs'),
              errorType: 'grammar',
              languageCode: 'Spanish',
            )).called(1);
      });
    });

    group('chat', () {
      test('returns response on successful API call', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '¡Hola! ¿Cómo estás hoy?'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        final result = await service.chat(
          message: 'Hola',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        expect(result.isSuccess, isTrue);
        expect(result.message, contains('Hola'));
      });

      test('includes conversation history in prompt', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: captureAny(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': 'Response'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        await service.chat(
          message: 'New message',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
          conversationHistory: [
            {'role': 'user', 'content': 'Previous message'},
            {'role': 'assistant', 'content': 'Previous response'},
          ],
        );

        final captured = verify(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: captureAny(named: 'data'),
            )).captured;

        final data = captured.last as Map<String, dynamic>;
        final prompt =
            data['contents'][0]['parts'][0]['text'] as String;
        expect(prompt, contains('Previous message'));
        expect(prompt, contains('Previous response'));
      });

      test('logs conversation to Opik', () async {
        when(() => mockDio.post(
              any(),
              queryParameters: any(named: 'queryParameters'),
              data: any(named: 'data'),
            )).thenAnswer((_) async => Response(
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': 'AI response'}
                      ]
                    }
                  }
                ]
              },
              statusCode: 200,
              requestOptions: RequestOptions(path: ''),
            ));

        await service.chat(
          message: 'User message',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        verify(() => mockOpik.logConversationTurn(
              conversationId: any(named: 'conversationId'),
              userMessage: 'User message',
              aiResponse: 'AI response',
              durationMs: any(named: 'durationMs'),
              languageCode: 'Spanish',
              model: any(named: 'model'),
            )).called(1);
      });

      test('returns error message when disabled', () async {
        final disabledService = GeminiService(
          opikService: mockOpik,
          dio: mockDio,
          apiKey: 'PLACEHOLDER_GEMINI_KEY',
        );

        final result = await disabledService.chat(
          message: 'Hola',
          targetLanguage: 'Spanish',
          userLevel: 'beginner',
        );

        expect(result.isSuccess, isFalse);
        expect(result.error, isNotNull);
      });
    });
  });
}
