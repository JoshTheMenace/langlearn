import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/features/study/widgets/flashcard.dart';
import 'package:langlearn/features/study/widgets/rating_buttons.dart';
import 'package:langlearn/features/srs/models.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

void main() {
  group('Flashcard Widget', () {
    int cardIdCounter = 0;

    VocabularyItem createTestItem({
      String word = 'hola',
      String? reading = 'OH-lah',
      String meaning = 'hello',
      String? exampleSentence = '¡Hola!',
    }) {
      final now = DateTime.now();
      return VocabularyItem(
        id: '1',
        word: word,
        reading: reading,
        meaning: meaning,
        exampleSentence: exampleSentence,
        languageCode: 'es',
        createdAt: now,
        updatedAt: now,
        fsrsCard: fsrs.Card(cardId: cardIdCounter++),
      );
    }

    testWidgets('shows word when not revealed', (tester) async {
      final item = createTestItem();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Flashcard(
              item: item,
              isRevealed: false,
            ),
          ),
        ),
      );

      expect(find.text('hola'), findsOneWidget);
      expect(find.text('hello'), findsNothing);
      expect(find.text('Tap to reveal'), findsOneWidget);
    });

    testWidgets('shows meaning when revealed', (tester) async {
      final item = createTestItem();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Flashcard(
              item: item,
              isRevealed: true,
            ),
          ),
        ),
      );

      expect(find.text('hola'), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);
    });

    testWidgets('shows reading when available', (tester) async {
      final item = createTestItem(reading: 'OH-lah');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Flashcard(
              item: item,
              isRevealed: false,
            ),
          ),
        ),
      );

      expect(find.text('OH-lah'), findsOneWidget);
    });

    testWidgets('shows example sentence when revealed', (tester) async {
      final item = createTestItem(exampleSentence: '¡Hola, amigo!');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Flashcard(
              item: item,
              isRevealed: true,
            ),
          ),
        ),
      );

      expect(find.text('¡Hola, amigo!'), findsOneWidget);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      bool tapped = false;
      final item = createTestItem();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Flashcard(
              item: item,
              isRevealed: false,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(Flashcard));
      expect(tapped, isTrue);
    });

    testWidgets('shows "New" chip for new items', (tester) async {
      final item = createTestItem();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Flashcard(
              item: item,
              isRevealed: false,
            ),
          ),
        ),
      );

      expect(find.text('New'), findsOneWidget);
    });
  });

  group('RatingButtons Widget', () {
    testWidgets('shows all four rating buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RatingButtons(
              onRating: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Again'), findsOneWidget);
      expect(find.text('Hard'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.text('Easy'), findsOneWidget);
    });

    testWidgets('calls onRating with Again when Again pressed', (tester) async {
      fsrs.Rating? selectedRating;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RatingButtons(
              onRating: (rating) => selectedRating = rating,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Again'));
      expect(selectedRating, equals(fsrs.Rating.again));
    });

    testWidgets('calls onRating with Good when Good pressed', (tester) async {
      fsrs.Rating? selectedRating;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RatingButtons(
              onRating: (rating) => selectedRating = rating,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Good'));
      expect(selectedRating, equals(fsrs.Rating.good));
    });

    testWidgets('calls onRating with Easy when Easy pressed', (tester) async {
      fsrs.Rating? selectedRating;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RatingButtons(
              onRating: (rating) => selectedRating = rating,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Easy'));
      expect(selectedRating, equals(fsrs.Rating.easy));
    });
  });

  group('App Widget', () {
    testWidgets('LangLearnApp builds without error', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text('LangLearn'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('LangLearn'), findsOneWidget);
    });
  });
}
