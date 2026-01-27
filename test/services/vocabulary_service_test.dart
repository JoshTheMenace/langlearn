import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/services/vocabulary_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  // Initialize FFI for desktop testing
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('VocabularyService', () {
    late VocabularyService service;
    late Database db;

    setUp(() async {
      // Create in-memory database for testing
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE vocabulary (
                id TEXT PRIMARY KEY,
                word TEXT NOT NULL,
                reading TEXT,
                meaning TEXT NOT NULL,
                example_sentence TEXT,
                language_code TEXT NOT NULL,
                level TEXT DEFAULT 'beginner',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE card_state (
                vocabulary_id TEXT PRIMARY KEY,
                due TEXT NOT NULL,
                stability REAL NOT NULL,
                difficulty REAL NOT NULL,
                elapsed_days INTEGER NOT NULL,
                scheduled_days INTEGER NOT NULL,
                reps INTEGER NOT NULL,
                lapses INTEGER NOT NULL,
                state INTEGER NOT NULL,
                last_review TEXT
              )
            ''');
          },
        ),
      );

      service = VocabularyService(getDatabase: () async => db);
    });

    tearDown(() async {
      await db.close();
    });

    group('availableLanguages', () {
      test('contains Spanish and Japanese', () {
        expect(VocabularyService.availableLanguages.containsKey('es'), isTrue);
        expect(VocabularyService.availableLanguages.containsKey('ja'), isTrue);
      });

      test('Spanish has asset path', () {
        final spanish = VocabularyService.availableLanguages['es']!;
        expect(spanish.isAvailable, isTrue);
        expect(spanish.name, equals('Spanish'));
      });

      test('French does not have asset path yet', () {
        final french = VocabularyService.availableLanguages['fr']!;
        expect(french.isAvailable, isFalse);
      });
    });

    group('importVocabulary', () {
      test('imports vocabulary data', () async {
        final vocabulary = [
          VocabularyData(
            word: 'hola',
            reading: 'OH-lah',
            meaning: 'hello',
            example: '¡Hola!',
            level: 'beginner',
          ),
          VocabularyData(
            word: 'adiós',
            meaning: 'goodbye',
          ),
        ];

        final count = await service.importVocabulary('es', vocabulary);

        expect(count, equals(2));
      });

      test('creates card state for each item', () async {
        final vocabulary = [
          VocabularyData(word: 'hola', meaning: 'hello'),
        ];

        await service.importVocabulary('es', vocabulary);

        final items = await service.getVocabulary('es');
        expect(items, hasLength(1));
        expect(items[0].fsrsCard, isNotNull);
        expect(items[0].isNew, isTrue);
      });
    });

    group('getVocabulary', () {
      test('returns empty list for no vocabulary', () async {
        final items = await service.getVocabulary('es');
        expect(items, isEmpty);
      });

      test('returns vocabulary for specific language', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
        ]);
        await service.importVocabulary('ja', [
          VocabularyData(word: 'こんにちは', meaning: 'hello'),
        ]);

        final esItems = await service.getVocabulary('es');
        final jaItems = await service.getVocabulary('ja');

        expect(esItems, hasLength(1));
        expect(esItems[0].word, equals('hola'));

        expect(jaItems, hasLength(1));
        expect(jaItems[0].word, equals('こんにちは'));
      });
    });

    group('getVocabularyItem', () {
      test('returns null for non-existent item', () async {
        final item = await service.getVocabularyItem('non-existent');
        expect(item, isNull);
      });

      test('returns item with card state', () async {
        await service.importVocabulary('es', [
          VocabularyData(
            word: 'hola',
            reading: 'OH-lah',
            meaning: 'hello',
          ),
        ]);

        final items = await service.getVocabulary('es');
        final item = await service.getVocabularyItem(items[0].id);

        expect(item, isNotNull);
        expect(item!.word, equals('hola'));
        expect(item.reading, equals('OH-lah'));
      });
    });

    group('updateCardState', () {
      test('updates card state in database', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
        ]);

        final items = await service.getVocabulary('es');
        var item = items[0];

        // Simulate a review
        final updatedCard = item.fsrsCard
          ..reps = 1
          ..stability = 1.5;
        item = item.copyWithCard(updatedCard);

        await service.updateCardState(item);

        final retrieved = await service.getVocabularyItem(item.id);
        expect(retrieved!.fsrsCard.reps, equals(1));
      });
    });

    group('getVocabularyCount', () {
      test('returns 0 for empty vocabulary', () async {
        final count = await service.getVocabularyCount('es');
        expect(count, equals(0));
      });

      test('returns correct count', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
          VocabularyData(word: 'adiós', meaning: 'goodbye'),
          VocabularyData(word: 'gracias', meaning: 'thank you'),
        ]);

        final count = await service.getVocabularyCount('es');
        expect(count, equals(3));
      });
    });

    group('isLanguageImported', () {
      test('returns false for not imported language', () async {
        final imported = await service.isLanguageImported('es');
        expect(imported, isFalse);
      });

      test('returns true for imported language', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
        ]);

        final imported = await service.isLanguageImported('es');
        expect(imported, isTrue);
      });
    });

    group('deleteLanguageVocabulary', () {
      test('removes all vocabulary for language', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
          VocabularyData(word: 'adiós', meaning: 'goodbye'),
        ]);

        await service.deleteLanguageVocabulary('es');

        final count = await service.getVocabularyCount('es');
        expect(count, equals(0));
      });

      test('does not affect other languages', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
        ]);
        await service.importVocabulary('ja', [
          VocabularyData(word: 'こんにちは', meaning: 'hello'),
        ]);

        await service.deleteLanguageVocabulary('es');

        final esCount = await service.getVocabularyCount('es');
        final jaCount = await service.getVocabularyCount('ja');

        expect(esCount, equals(0));
        expect(jaCount, equals(1));
      });
    });

    group('getKnownVocabulary', () {
      test('returns empty list for no reviewed items', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
        ]);

        final known = await service.getKnownVocabulary('es');
        expect(known, isEmpty);
      });

      test('returns words that have been reviewed', () async {
        await service.importVocabulary('es', [
          VocabularyData(word: 'hola', meaning: 'hello'),
          VocabularyData(word: 'adiós', meaning: 'goodbye'),
        ]);

        // Simulate reviewing 'hola'
        final items = await service.getVocabulary('es');
        final hola = items.firstWhere((i) => i.word == 'hola');
        final reviewedCard = hola.fsrsCard..reps = 1;
        await service.updateCardState(hola.copyWithCard(reviewedCard));

        final known = await service.getKnownVocabulary('es');
        expect(known, hasLength(1));
        expect(known[0], equals('hola'));
      });
    });
  });

  group('VocabularyData', () {
    test('parses from JSON correctly', () {
      final json = {
        'word': 'hola',
        'reading': 'OH-lah',
        'meaning': 'hello',
        'example': '¡Hola!',
        'level': 'beginner',
      };

      final data = VocabularyData.fromJson(json);

      expect(data.word, equals('hola'));
      expect(data.reading, equals('OH-lah'));
      expect(data.meaning, equals('hello'));
      expect(data.example, equals('¡Hola!'));
      expect(data.level, equals('beginner'));
    });

    test('handles missing optional fields', () {
      final json = {
        'word': 'hola',
        'meaning': 'hello',
      };

      final data = VocabularyData.fromJson(json);

      expect(data.reading, isNull);
      expect(data.example, isNull);
      expect(data.level, equals('beginner'));
    });
  });
}
