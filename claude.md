# LangLearn - AI-Powered Language Learning App

## Project Overview

LangLearn is a next-generation language learning application built entirely in Flutter. It leverages Gemini AI for personalized, adaptive learning with realtime voice conversations, and uses Comet Opik for full LLM observability.

**Target**: Hackathon MVP - Simple, functional, well-tested, all-in-one Flutter app

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         FLUTTER APP (ALL-IN-ONE)                         │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                         UI LAYER                                    │ │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐           │ │
│  │  │  Study   │  │  Voice   │  │ Progress │  │ Language │           │ │
│  │  │  Screen  │  │   Chat   │  │  Screen  │  │  Select  │           │ │
│  │  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬─────┘           │ │
│  └───────┼─────────────┼─────────────┼─────────────┼─────────────────┘ │
│          │             │             │             │                    │
│  ┌───────┴─────────────┴─────────────┴─────────────┴─────────────────┐ │
│  │                    STATE MANAGEMENT (Riverpod)                     │ │
│  └───────┬─────────────┬─────────────┬─────────────┬─────────────────┘ │
│          │             │             │             │                    │
│  ┌───────┴───┐  ┌──────┴──────┐  ┌──┴───┐  ┌─────┴─────┐              │
│  │    SRS    │  │   Gemini    │  │Learner│  │  Vocab    │              │
│  │  Engine   │  │   Service   │  │ Model │  │ Download  │              │
│  │  (FSRS)   │  │ (Live API)  │  │       │  │  Service  │              │
│  └───────────┘  └──────┬──────┘  └───────┘  └───────────┘              │
│                        │                                                │
│  ┌─────────────────────┴────────────────────────────────────────────┐  │
│  │                      OPIK SERVICE (REST API)                      │  │
│  │              Traces all LLM calls for observability               │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                    LOCAL STORAGE                                    │ │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐              │ │
│  │  │   SQLite     │  │    Hive      │  │  Secure      │              │ │
│  │  │ (Vocab/SRS)  │  │ (Preferences)│  │  Storage     │              │ │
│  │  └──────────────┘  └──────────────┘  └──────────────┘              │ │
│  └────────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                    ┌───────────────┼───────────────┐
                    ▼               ▼               ▼
            ┌─────────────┐ ┌─────────────┐ ┌─────────────┐
            │   Gemini    │ │  Opik Cloud │ │   Vocab     │
            │  Live API   │ │  (Tracing)  │ │   Source    │
            └─────────────┘ └─────────────┘ └─────────────┘
```

---

## The Four Pillars (Hackathon-Simplified)

### Pillar 1: Adaptive SRS Engine

**Goal**: Smart spaced repetition using the FSRS algorithm

**Implementation**: Using [dart-fsrs](https://pub.dev/packages/fsrs) package

**Key Features**:
- FSRS v5 algorithm (state-of-the-art spaced repetition)
- Multi-signal tracking: correctness, response time
- Configurable retention rate (default 90%)
- Learning steps for new cards

**Data Model**:
```dart
// Using FSRS package models
import 'package:fsrs/fsrs.dart';

class VocabularyItem {
  final String id;
  final String word;
  final String reading;       // pronunciation/romanization
  final String meaning;
  final String? exampleSentence;
  final String sourceLanguage;
  final String targetLanguage;

  // FSRS scheduling data
  Card fsrsCard;  // From fsrs package
}

class ReviewResult {
  final String itemId;
  final Rating rating;  // Again, Hard, Good, Easy (from fsrs)
  final int responseTimeMs;
  final DateTime timestamp;
}
```

**FSRS Usage**:
```dart
import 'package:fsrs/fsrs.dart';

class SRSEngine {
  final FSRS fsrs = FSRS(Parameters()
    ..requestRetention = 0.9  // 90% target retention
  );

  SchedulingCards scheduleReview(Card card, Rating rating) {
    return fsrs.repeat(card, DateTime.now())[rating]!;
  }

  List<VocabularyItem> getDueItems(List<VocabularyItem> items) {
    final now = DateTime.now();
    return items
      .where((item) => item.fsrsCard.due.isBefore(now))
      .toList()
      ..sort((a, b) => a.fsrsCard.due.compareTo(b.fsrsCard.due));
  }
}
```

**Key Files**:
- `lib/features/srs/engine.dart` - SRS engine wrapping FSRS
- `lib/features/srs/models.dart` - Data models
- `lib/features/srs/providers.dart` - Riverpod providers
- `test/features/srs/engine_test.dart` - Unit tests

---

### Pillar 2: Generative AI Layer (Gemini Live API)

**Goal**: Real-time voice conversations and AI-powered content generation

**Implementation**: [Firebase AI Logic](https://firebase.google.com/docs/ai-logic/live-api) with Gemini Live API

**Key Features**:
- Real-time bidirectional audio streaming
- Voice Activity Detection (VAD)
- Barge-in capability (interrupt AI mid-response)
- 24 language support with natural TTS
- Text generation for sentences/explanations

**Core Services**:
```dart
// lib/services/gemini_service.dart
import 'package:firebase_ai/firebase_ai.dart';

class GeminiService {
  late final GenerativeModel _textModel;
  late final LiveSession _liveSession;
  final OpikService _opik;

  GeminiService(this._opik) {
    _textModel = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-2.5-flash',
    );
  }

  /// Generate example sentences for a word
  Future<List<String>> generateSentences({
    required String word,
    required String targetLanguage,
    required String userLevel,
    required List<String> knownVocab,
    int count = 3,
  }) async {
    final startTime = DateTime.now();

    final prompt = '''
Generate $count simple sentences in $targetLanguage using the word "$word".
User level: $userLevel
Only use vocabulary from this list (plus the target word): ${knownVocab.join(', ')}
Return as JSON array of strings.
''';

    final response = await _textModel.generateContent([Content.text(prompt)]);

    // Log to Opik
    await _opik.logTrace(
      name: 'generate_sentences',
      input: {'word': word, 'language': targetLanguage, 'level': userLevel},
      output: {'sentences': response.text},
      durationMs: DateTime.now().difference(startTime).inMilliseconds,
    );

    return _parseSentences(response.text ?? '[]');
  }

  /// Start real-time voice conversation
  Future<LiveSession> startVoiceChat({
    required String targetLanguage,
    required String userLevel,
    required String systemPrompt,
  }) async {
    _liveSession = await FirebaseAI.googleAI().liveModel(
      model: 'gemini-2.5-flash-live',
      config: LiveGenerationConfig(
        speechConfig: SpeechConfig(
          voiceConfig: VoiceConfig(prebuiltVoiceConfig:
            PrebuiltVoiceConfig(voiceName: 'Kore')  // Natural voice
          ),
        ),
        systemInstruction: Content.text(systemPrompt),
      ),
    ).connect();

    return _liveSession;
  }

  /// Get error explanation
  Future<ErrorExplanation> explainError({
    required String userInput,
    required String correctForm,
    required String targetLanguage,
  }) async {
    final startTime = DateTime.now();

    final prompt = '''
The user wrote: "$userInput"
The correct form is: "$correctForm"
Language: $targetLanguage

Explain the mistake clearly and concisely. Include:
1. What was wrong
2. The grammar rule
3. A tip to remember

Return as JSON with fields: explanation, rule, tip
''';

    final response = await _textModel.generateContent([Content.text(prompt)]);

    await _opik.logTrace(
      name: 'explain_error',
      input: {'userInput': userInput, 'correctForm': correctForm},
      output: response.text,
      durationMs: DateTime.now().difference(startTime).inMilliseconds,
    );

    return ErrorExplanation.fromJson(response.text ?? '{}');
  }
}
```

**Voice Chat Flow**:
```dart
// lib/features/chat/voice_chat_screen.dart
class VoiceChatScreen extends ConsumerStatefulWidget {
  // Real-time voice conversation with AI tutor

  void _startConversation() async {
    final session = await ref.read(geminiServiceProvider).startVoiceChat(
      targetLanguage: 'Spanish',
      userLevel: 'beginner',
      systemPrompt: '''
You are a friendly language tutor. Speak in simple Spanish.
Gently correct mistakes. Stay encouraging.
''',
    );

    // Send audio stream from microphone
    session.sendAudioStream(_microphoneStream);

    // Receive and play AI audio responses
    session.receiveAudioStream.listen((audioData) {
      _audioPlayer.playStream(audioData);
    });
  }
}
```

**Key Files**:
- `lib/services/gemini_service.dart` - Gemini API wrapper
- `lib/features/chat/voice_chat_screen.dart` - Voice UI
- `lib/features/chat/providers.dart` - Chat state
- `test/services/gemini_service_test.dart` - Tests (mocked)

---

### Pillar 3: Learner Model

**Goal**: Track learner progress for personalization

**Key Features**:
- Knowledge state per vocabulary item
- Session history and patterns
- Error categorization
- Multi-language progress tracking

**Data Model**:
```dart
// lib/features/learner/models.dart

class LearnerProfile {
  final String id;
  final String nativeLanguage;
  final List<LanguageProgress> languages;
  final List<String> interests;
  final int dailyGoalMinutes;
  final DateTime createdAt;
}

class LanguageProgress {
  final String languageCode;
  final String languageName;
  final String level;  // beginner, intermediate, advanced
  final int totalItemsLearned;
  final int currentStreak;
  final Duration totalStudyTime;
  final DateTime lastStudyDate;
}

class KnowledgeState {
  final String vocabularyItemId;
  final double recallProbability;  // 0.0 - 1.0
  final int timesReviewed;
  final int timesCorrect;
  final int avgResponseTimeMs;
  final List<String> commonErrors;
}

class StudySession {
  final String id;
  final String languageCode;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int itemsReviewed;
  final int correctCount;
  final List<ReviewResult> reviews;
}
```

**Key Files**:
- `lib/features/learner/models.dart` - Data models
- `lib/features/learner/repository.dart` - Data persistence
- `lib/features/learner/providers.dart` - State management
- `test/features/learner/repository_test.dart` - Tests

---

### Pillar 4: Context Engine (Simplified)

**Goal**: Smart study recommendations and motivation

**Key Features**:
- Streak tracking
- Optimal session length recommendations
- Due item notifications
- Study time pattern detection

**Data Model**:
```dart
// lib/features/context/models.dart

class StudyRecommendation {
  final String optimalTime;  // "morning", "afternoon", "evening"
  final int recommendedDurationMinutes;
  final int itemsDue;
  final int streakDays;
  final String motivationalMessage;
}

class ContextService {
  StudyRecommendation getRecommendation(LearnerProfile profile, List<StudySession> history) {
    final avgSessionLength = _calculateAvgSessionLength(history);
    final bestTime = _detectBestStudyTime(history);
    final streak = _calculateStreak(history);
    final dueItems = _countDueItems(profile);

    return StudyRecommendation(
      optimalTime: bestTime,
      recommendedDurationMinutes: min(avgSessionLength + 5, 30),
      itemsDue: dueItems,
      streakDays: streak,
      motivationalMessage: _getMotivation(streak, dueItems),
    );
  }
}
```

**Key Files**:
- `lib/features/context/service.dart` - Context analysis
- `lib/features/context/providers.dart` - State
- `test/features/context/service_test.dart` - Tests

---

## Opik Integration (REST API)

**Goal**: Full observability for all LLM interactions

**Implementation**: Direct REST API calls to Opik Cloud

**Base URL**: `https://www.comet.com/opik/api/v1` (Cloud)

**Service Implementation**:
```dart
// lib/services/opik_service.dart
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

class OpikService {
  final Dio _dio;
  final String _apiKey;
  final String _workspaceName;
  final String _projectName;
  final _uuid = const Uuid();

  OpikService({
    required String apiKey,
    required String workspaceName,
    String projectName = 'langlearn',
  }) : _apiKey = apiKey,
       _workspaceName = workspaceName,
       _projectName = projectName,
       _dio = Dio(BaseOptions(
         baseUrl: 'https://www.comet.com/opik/api/v1',
         headers: {
           'Authorization': 'Bearer $apiKey',
           'Content-Type': 'application/json',
         },
       ));

  /// Log a trace for an LLM operation
  Future<void> logTrace({
    required String name,
    required Map<String, dynamic> input,
    required dynamic output,
    required int durationMs,
    Map<String, dynamic>? metadata,
    String? parentSpanId,
  }) async {
    final traceId = _uuid.v4();
    final spanId = _uuid.v4();

    try {
      // Create trace
      await _dio.post('/private/traces', data: {
        'id': traceId,
        'name': name,
        'project_name': _projectName,
        'start_time': DateTime.now().subtract(Duration(milliseconds: durationMs)).toIso8601String(),
        'end_time': DateTime.now().toIso8601String(),
        'input': input,
        'output': output,
        'metadata': metadata ?? {},
      });

      // Create span within trace
      await _dio.post('/private/spans', data: {
        'id': spanId,
        'trace_id': traceId,
        'parent_span_id': parentSpanId,
        'name': name,
        'type': 'llm',
        'start_time': DateTime.now().subtract(Duration(milliseconds: durationMs)).toIso8601String(),
        'end_time': DateTime.now().toIso8601String(),
        'input': input,
        'output': output,
        'metadata': {
          'duration_ms': durationMs,
          ...?metadata,
        },
      });
    } catch (e) {
      // Log locally if Opik fails - don't break the app
      print('Opik logging failed: $e');
    }
  }

  /// Log a conversation turn
  Future<void> logConversationTurn({
    required String conversationId,
    required String userMessage,
    required String aiResponse,
    required int durationMs,
    String? languageCode,
  }) async {
    await logTrace(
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
        'language': languageCode,
      },
    );
  }

  /// Log sentence generation
  Future<void> logSentenceGeneration({
    required String word,
    required String language,
    required List<String> sentences,
    required int durationMs,
  }) async {
    await logTrace(
      name: 'generate_sentences',
      input: {
        'word': word,
        'language': language,
      },
      output: {
        'sentences': sentences,
        'count': sentences.length,
      },
      durationMs: durationMs,
    );
  }

  /// Log error explanation
  Future<void> logErrorExplanation({
    required String userInput,
    required String correctForm,
    required String explanation,
    required int durationMs,
  }) async {
    await logTrace(
      name: 'error_explanation',
      input: {
        'user_input': userInput,
        'correct_form': correctForm,
      },
      output: {
        'explanation': explanation,
      },
      durationMs: durationMs,
    );
  }

  /// Get project metrics (for analytics display)
  Future<Map<String, dynamic>> getProjectMetrics() async {
    final response = await _dio.get('/private/projects/$_projectName/metrics');
    return response.data;
  }
}
```

**What Gets Traced**:
- All Gemini text generation calls
- Voice conversation turns
- Error explanations
- Response latencies
- Token usage (when available)

**Dashboard**: View traces at [comet.com/opik](https://www.comet.com/site/products/opik/)

**Key Files**:
- `lib/services/opik_service.dart` - Opik REST client
- `test/services/opik_service_test.dart` - Tests

---

## Vocabulary Download Service

**Goal**: Download vocabulary packs when user selects a language

**Implementation**:
```dart
// lib/services/vocabulary_service.dart

class VocabularyService {
  final Dio _dio;
  final Database _db;

  /// Available language packs
  static const languagePacks = {
    'es': 'Spanish',
    'fr': 'French',
    'de': 'German',
    'ja': 'Japanese',
    'ko': 'Korean',
    'zh': 'Chinese (Mandarin)',
    'it': 'Italian',
    'pt': 'Portuguese',
    'ru': 'Russian',
    'ar': 'Arabic',
  };

  /// Download vocabulary pack for a language
  Future<void> downloadLanguagePack(String languageCode) async {
    // Could use various sources:
    // - GitHub raw files
    // - Firebase Storage
    // - Custom API

    final response = await _dio.get(
      'https://raw.githubusercontent.com/langlearn/vocab-packs/main/$languageCode/basic.json'
    );

    final List<dynamic> items = jsonDecode(response.data);

    for (final item in items) {
      await _db.insert('vocabulary', {
        'id': const Uuid().v4(),
        'word': item['word'],
        'reading': item['reading'],
        'meaning': item['meaning'],
        'example_sentence': item['example'],
        'language_code': languageCode,
        'level': item['level'] ?? 'beginner',
        // Initialize FSRS card data
        'fsrs_state': Card().toJson(),
      });
    }
  }

  /// Get available vocabulary for a language
  Future<List<VocabularyItem>> getVocabulary(String languageCode) async {
    final results = await _db.query(
      'vocabulary',
      where: 'language_code = ?',
      whereArgs: [languageCode],
    );
    return results.map((r) => VocabularyItem.fromMap(r)).toList();
  }
}
```

**Vocabulary JSON Format**:
```json
[
  {
    "word": "hola",
    "reading": "OH-lah",
    "meaning": "hello",
    "example": "¡Hola! ¿Cómo estás?",
    "level": "beginner"
  },
  {
    "word": "gracias",
    "reading": "GRAH-see-ahs",
    "meaning": "thank you",
    "example": "Muchas gracias por tu ayuda.",
    "level": "beginner"
  }
]
```

**Key Files**:
- `lib/services/vocabulary_service.dart` - Download & storage
- `lib/features/language_select/screen.dart` - Language picker UI
- `test/services/vocabulary_service_test.dart` - Tests

---

## Technology Stack

### Flutter Dependencies
```yaml
# pubspec.yaml
name: langlearn
description: AI-powered language learning app

environment:
  sdk: ^3.8.1

dependencies:
  flutter:
    sdk: flutter

  # State Management
  flutter_riverpod: ^2.5.1
  riverpod_annotation: ^2.3.5

  # Spaced Repetition
  fsrs: ^2.0.0

  # HTTP & Networking
  dio: ^5.4.3

  # Local Storage
  sqflite: ^2.3.2
  hive: ^2.2.3
  hive_flutter: ^1.1.0
  flutter_secure_storage: ^9.0.0

  # Firebase & Gemini
  firebase_core: ^2.27.0
  firebase_ai: ^0.1.0

  # Audio
  just_audio: ^0.9.37
  record: ^5.0.5
  permission_handler: ^11.3.0

  # UI
  google_fonts: ^6.2.1
  flutter_animate: ^4.5.0

  # Utilities
  uuid: ^4.3.3
  intl: ^0.19.0
  equatable: ^2.0.5

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0
  riverpod_generator: ^2.4.0
  build_runner: ^2.4.9
  mockito: ^5.4.4
  mocktail: ^1.0.3

flutter:
  uses-material-design: true
```

---

## Project Structure

```
langlearn/
├── lib/
│   ├── main.dart                    # App entry point
│   ├── app/
│   │   ├── app.dart                 # MaterialApp configuration
│   │   ├── router.dart              # Navigation/routing
│   │   └── theme.dart               # App theming
│   │
│   ├── features/
│   │   ├── study/                   # Flashcard study feature
│   │   │   ├── screens/
│   │   │   │   ├── study_screen.dart
│   │   │   │   └── review_screen.dart
│   │   │   ├── widgets/
│   │   │   │   ├── flashcard.dart
│   │   │   │   └── rating_buttons.dart
│   │   │   ├── providers.dart
│   │   │   └── models.dart
│   │   │
│   │   ├── chat/                    # Voice chat feature
│   │   │   ├── screens/
│   │   │   │   └── voice_chat_screen.dart
│   │   │   ├── widgets/
│   │   │   │   ├── chat_bubble.dart
│   │   │   │   └── voice_indicator.dart
│   │   │   └── providers.dart
│   │   │
│   │   ├── progress/                # Progress tracking
│   │   │   ├── screens/
│   │   │   │   └── progress_screen.dart
│   │   │   ├── widgets/
│   │   │   │   ├── streak_card.dart
│   │   │   │   └── stats_chart.dart
│   │   │   └── providers.dart
│   │   │
│   │   ├── language_select/         # Language selection
│   │   │   ├── screens/
│   │   │   │   └── language_select_screen.dart
│   │   │   └── providers.dart
│   │   │
│   │   ├── learner/                 # Learner model
│   │   │   ├── models.dart
│   │   │   ├── repository.dart
│   │   │   └── providers.dart
│   │   │
│   │   ├── srs/                     # SRS engine
│   │   │   ├── engine.dart
│   │   │   ├── models.dart
│   │   │   └── providers.dart
│   │   │
│   │   └── context/                 # Context engine
│   │       ├── service.dart
│   │       └── providers.dart
│   │
│   ├── services/
│   │   ├── gemini_service.dart      # Gemini API wrapper
│   │   ├── opik_service.dart        # Opik REST client
│   │   ├── vocabulary_service.dart  # Vocab download
│   │   └── audio_service.dart       # Audio recording/playback
│   │
│   ├── core/
│   │   ├── database/
│   │   │   ├── database.dart        # SQLite setup
│   │   │   └── migrations.dart      # DB migrations
│   │   ├── config.dart              # App configuration
│   │   └── constants.dart           # App constants
│   │
│   └── shared/
│       ├── widgets/                 # Shared widgets
│       │   ├── loading_indicator.dart
│       │   └── error_view.dart
│       └── extensions/              # Dart extensions
│           └── datetime_ext.dart
│
├── test/
│   ├── features/
│   │   ├── srs/
│   │   │   └── engine_test.dart
│   │   ├── learner/
│   │   │   └── repository_test.dart
│   │   └── context/
│   │       └── service_test.dart
│   ├── services/
│   │   ├── gemini_service_test.dart
│   │   ├── opik_service_test.dart
│   │   └── vocabulary_service_test.dart
│   └── widget_test.dart
│
├── integration_test/
│   └── app_test.dart                # End-to-end tests
│
├── pubspec.yaml
├── claude.md                        # This file
├── QUESTIONS.md                     # Remaining questions
└── README.md
```

---

## Test-First Development Plan

### SRS Engine Tests
```dart
// test/features/srs/engine_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart';
import 'package:langlearn/features/srs/engine.dart';

void main() {
  group('SRSEngine', () {
    late SRSEngine engine;

    setUp(() {
      engine = SRSEngine();
    });

    test('new card starts with correct initial state', () {
      final card = engine.createNewCard();
      expect(card.state, equals(State.newState));
      expect(card.due.isBefore(DateTime.now().add(Duration(seconds: 1))), isTrue);
    });

    test('correct review increases interval', () {
      var card = engine.createNewCard();
      final before = card.scheduledDays;

      card = engine.reviewCard(card, Rating.good);

      expect(card.scheduledDays, greaterThan(before));
    });

    test('incorrect review decreases interval', () {
      var card = engine.createNewCard();
      // First make it a review card
      card = engine.reviewCard(card, Rating.good);
      card = engine.reviewCard(card, Rating.good);
      card = engine.reviewCard(card, Rating.good);

      final before = card.scheduledDays;
      card = engine.reviewCard(card, Rating.again);

      expect(card.scheduledDays, lessThan(before));
    });

    test('getDueItems returns only due cards', () {
      final items = [
        VocabularyItem(id: '1', fsrsCard: Card()..due = DateTime.now().subtract(Duration(hours: 1))),
        VocabularyItem(id: '2', fsrsCard: Card()..due = DateTime.now().add(Duration(hours: 1))),
        VocabularyItem(id: '3', fsrsCard: Card()..due = DateTime.now().subtract(Duration(minutes: 30))),
      ];

      final due = engine.getDueItems(items);

      expect(due.length, equals(2));
      expect(due.map((i) => i.id), containsAll(['1', '3']));
    });

    test('getDueItems sorts by due date', () {
      final items = [
        VocabularyItem(id: '1', fsrsCard: Card()..due = DateTime.now().subtract(Duration(hours: 1))),
        VocabularyItem(id: '2', fsrsCard: Card()..due = DateTime.now().subtract(Duration(hours: 3))),
        VocabularyItem(id: '3', fsrsCard: Card()..due = DateTime.now().subtract(Duration(hours: 2))),
      ];

      final due = engine.getDueItems(items);

      expect(due[0].id, equals('2'));  // Most overdue first
      expect(due[1].id, equals('3'));
      expect(due[2].id, equals('1'));
    });
  });
}
```

### Opik Service Tests
```dart
// test/services/opik_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:dio/dio.dart';
import 'package:langlearn/services/opik_service.dart';

class MockDio extends Mock implements Dio {}

void main() {
  group('OpikService', () {
    late OpikService opikService;
    late MockDio mockDio;

    setUp(() {
      mockDio = MockDio();
      opikService = OpikService(
        apiKey: 'test-key',
        workspaceName: 'test-workspace',
        dio: mockDio,  // Inject mock
      );
    });

    test('logTrace sends correct data to Opik API', () async {
      when(() => mockDio.post(any(), data: any(named: 'data')))
          .thenAnswer((_) async => Response(
                data: {'success': true},
                statusCode: 200,
                requestOptions: RequestOptions(),
              ));

      await opikService.logTrace(
        name: 'test_trace',
        input: {'prompt': 'hello'},
        output: 'world',
        durationMs: 100,
      );

      verify(() => mockDio.post('/private/traces', data: any(named: 'data'))).called(1);
      verify(() => mockDio.post('/private/spans', data: any(named: 'data'))).called(1);
    });

    test('logTrace handles errors gracefully', () async {
      when(() => mockDio.post(any(), data: any(named: 'data')))
          .thenThrow(DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.connectionError,
          ));

      // Should not throw - errors are caught and logged
      await expectLater(
        opikService.logTrace(
          name: 'test_trace',
          input: {},
          output: '',
          durationMs: 0,
        ),
        completes,
      );
    });
  });
}
```

### Learner Repository Tests
```dart
// test/features/learner/repository_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/features/learner/repository.dart';
import 'package:langlearn/features/learner/models.dart';

void main() {
  group('LearnerRepository', () {
    late LearnerRepository repository;

    setUp(() async {
      repository = LearnerRepository(inMemory: true);  // Use in-memory DB for tests
      await repository.initialize();
    });

    tearDown(() async {
      await repository.close();
    });

    test('saves and retrieves learner profile', () async {
      final profile = LearnerProfile(
        id: 'user-1',
        nativeLanguage: 'en',
        languages: [],
        interests: ['travel', 'food'],
        dailyGoalMinutes: 15,
      );

      await repository.saveProfile(profile);
      final retrieved = await repository.getProfile('user-1');

      expect(retrieved, isNotNull);
      expect(retrieved!.nativeLanguage, equals('en'));
      expect(retrieved.interests, equals(['travel', 'food']));
    });

    test('updates language progress', () async {
      await repository.saveProfile(LearnerProfile(id: 'user-1', nativeLanguage: 'en'));

      await repository.updateLanguageProgress('user-1', LanguageProgress(
        languageCode: 'es',
        languageName: 'Spanish',
        level: 'beginner',
        totalItemsLearned: 10,
        currentStreak: 5,
      ));

      final profile = await repository.getProfile('user-1');
      expect(profile!.languages.length, equals(1));
      expect(profile.languages[0].languageCode, equals('es'));
      expect(profile.languages[0].totalItemsLearned, equals(10));
    });

    test('calculates streak correctly', () async {
      await repository.saveProfile(LearnerProfile(id: 'user-1', nativeLanguage: 'en'));

      // Add sessions for 3 consecutive days
      for (int i = 2; i >= 0; i--) {
        await repository.saveSession(StudySession(
          id: 'session-$i',
          languageCode: 'es',
          startedAt: DateTime.now().subtract(Duration(days: i)),
          endedAt: DateTime.now().subtract(Duration(days: i)),
          itemsReviewed: 10,
          correctCount: 8,
        ));
      }

      final streak = await repository.calculateStreak('user-1');
      expect(streak, equals(3));
    });
  });
}
```

### Context Service Tests
```dart
// test/features/context/service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/features/context/service.dart';
import 'package:langlearn/features/learner/models.dart';

void main() {
  group('ContextService', () {
    late ContextService service;

    setUp(() {
      service = ContextService();
    });

    test('recommends appropriate session duration', () {
      final history = [
        StudySession(id: '1', itemsReviewed: 20, startedAt: DateTime.now(), endedAt: DateTime.now().add(Duration(minutes: 10))),
        StudySession(id: '2', itemsReviewed: 25, startedAt: DateTime.now(), endedAt: DateTime.now().add(Duration(minutes: 12))),
        StudySession(id: '3', itemsReviewed: 18, startedAt: DateTime.now(), endedAt: DateTime.now().add(Duration(minutes: 8))),
      ];

      final recommendation = service.getRecommendation(
        LearnerProfile(id: '1', nativeLanguage: 'en'),
        history,
      );

      // Should recommend around average + 5 min, capped at 30
      expect(recommendation.recommendedDurationMinutes, inInclusiveRange(10, 30));
    });

    test('detects optimal study time from history', () {
      final morningHistory = List.generate(10, (i) => StudySession(
        id: 'm$i',
        itemsReviewed: 20,
        correctCount: 18,  // 90% accuracy in morning
        startedAt: DateTime(2024, 1, 1, 8, 0),
        endedAt: DateTime(2024, 1, 1, 8, 15),
      ));

      final eveningHistory = List.generate(10, (i) => StudySession(
        id: 'e$i',
        itemsReviewed: 20,
        correctCount: 14,  // 70% accuracy in evening
        startedAt: DateTime(2024, 1, 1, 20, 0),
        endedAt: DateTime(2024, 1, 1, 20, 15),
      ));

      final recommendation = service.getRecommendation(
        LearnerProfile(id: '1', nativeLanguage: 'en'),
        [...morningHistory, ...eveningHistory],
      );

      expect(recommendation.optimalTime, equals('morning'));
    });

    test('returns encouraging message based on streak', () {
      final recommendation = service.getRecommendation(
        LearnerProfile(id: '1', nativeLanguage: 'en'),
        [],
        currentStreak: 7,
      );

      expect(recommendation.motivationalMessage, isNotEmpty);
      expect(recommendation.streakDays, equals(7));
    });
  });
}
```

---

## Implementation Phases

### Phase 1: Foundation (2-3 hours)
- [ ] Set up project structure
- [ ] Add dependencies to pubspec.yaml
- [ ] Configure SQLite database
- [ ] Set up Riverpod
- [ ] Write database tests

### Phase 2: SRS Engine (2-3 hours)
- [ ] Implement SRS engine with FSRS
- [ ] Create vocabulary models
- [ ] Write SRS tests
- [ ] Test with sample data

### Phase 3: Opik Integration (1-2 hours)
- [ ] Implement OpikService REST client
- [ ] Add tracing to all AI calls
- [ ] Write Opik service tests
- [ ] Verify traces appear in dashboard

### Phase 4: Gemini Integration (2-3 hours)
- [ ] Set up Firebase AI
- [ ] Implement text generation (sentences, explanations)
- [ ] Implement voice chat with Live API
- [ ] Write Gemini service tests (mocked)

### Phase 5: UI - Study Flow (2-3 hours)
- [ ] Language selection screen
- [ ] Flashcard study screen
- [ ] Review results screen
- [ ] Write widget tests

### Phase 6: UI - Voice Chat (2-3 hours)
- [ ] Voice chat screen
- [ ] Audio recording/playback
- [ ] Real-time transcription display
- [ ] Write widget tests

### Phase 7: Learner Model & Progress (2 hours)
- [ ] Implement learner repository
- [ ] Progress tracking screen
- [ ] Streak display
- [ ] Write repository tests

### Phase 8: Polish & Demo (1-2 hours)
- [ ] End-to-end testing
- [ ] Bug fixes
- [ ] Create demo vocabulary
- [ ] Prepare demo script

---

## Environment Setup

### Required API Keys
```dart
// lib/core/config.dart
class AppConfig {
  // Get from https://aistudio.google.com/app/apikey
  static const geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

  // Get from https://www.comet.com/account-settings/apiKeys
  static const opikApiKey = String.fromEnvironment('OPIK_API_KEY');
  static const opikWorkspace = String.fromEnvironment('OPIK_WORKSPACE');
}
```

### Running the App
```bash
# Install dependencies
flutter pub get

# Run with API keys
flutter run \
  --dart-define=GEMINI_API_KEY=your-key \
  --dart-define=OPIK_API_KEY=your-key \
  --dart-define=OPIK_WORKSPACE=your-workspace

# Run tests
flutter test

# Run with coverage
flutter test --coverage
```

---

## Key Design Decisions

1. **All-in-Flutter**: No separate backend - simpler deployment, faster development
2. **FSRS via dart-fsrs**: Proven algorithm, native Dart implementation
3. **Opik REST API**: Direct integration for LLM observability (hackathon sponsor)
4. **Gemini Live API**: Real-time voice via Firebase AI Logic
5. **SQLite + Hive**: Local-first data storage
6. **Riverpod**: Modern, testable state management
7. **Test-First**: Every feature has tests before implementation
8. **Generic Language Support**: Download vocabulary packs per language

---

## Resources

- [FSRS Dart Package](https://pub.dev/packages/fsrs)
- [FSRS GitHub](https://github.com/open-spaced-repetition/dart-fsrs)
- [Opik REST API](https://www.comet.com/docs/opik/reference/rest-api/overview)
- [Opik Documentation](https://www.comet.com/docs/opik/)
- [Gemini Live API](https://ai.google.dev/gemini-api/docs/live)
- [Firebase AI Logic](https://firebase.google.com/docs/ai-logic/live-api)
- [Flutter Riverpod](https://riverpod.dev/)
