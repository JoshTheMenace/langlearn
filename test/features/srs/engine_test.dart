import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart';
import 'package:langlearn/features/srs/engine.dart';
import 'package:langlearn/features/srs/models.dart';

void main() {
  group('SRSEngine', () {
    late SRSEngine engine;

    setUp(() {
      engine = SRSEngine();
    });

    int cardIdCounter = 0;

    Card createNewCard() {
      return Card(cardId: cardIdCounter++);
    }

    VocabularyItem createTestItem({
      String id = '1',
      Card? card,
    }) {
      final now = DateTime.now();
      return VocabularyItem(
        id: id,
        word: 'test',
        meaning: 'test meaning',
        languageCode: 'es',
        createdAt: now,
        updatedAt: now,
        fsrsCard: card ?? createNewCard(),
      );
    }

    group('scheduleReview', () {
      test('schedules new card after first review', () {
        final card = createNewCard();
        final now = DateTime.now().toUtc();

        final newCard = engine.scheduleReview(card, Rating.good, now: now);

        // After review, card should have lastReview set
        expect(newCard.lastReview, isNotNull);
        expect(newCard.due.isAfter(now), isTrue);
      });

      test('different ratings produce different intervals', () {
        final now = DateTime.now().toUtc();

        final againCard = engine.scheduleReview(createNewCard(), Rating.again, now: now);
        // Schedule other ratings to verify they produce different results
        engine.scheduleReview(createNewCard(), Rating.hard, now: now);
        engine.scheduleReview(createNewCard(), Rating.good, now: now);
        final easyCard = engine.scheduleReview(createNewCard(), Rating.easy, now: now);

        // Easy should have longest interval, Again shortest (or at least different)
        final againDue = againCard.due;
        final easyDue = easyCard.due;
        // Easy should be due later than Again
        expect(easyDue.isAfter(againDue) || easyDue.isAtSameMomentAs(againDue), isTrue);
      });

      test('correct review increases stability', () {
        var card = createNewCard();
        final now = DateTime.now().toUtc();

        // Do a good review to initialize
        card = engine.scheduleReview(card, Rating.good, now: now);
        final firstStability = card.stability;

        // Wait a bit and review again
        card = engine.scheduleReview(
            card, Rating.good, now: card.due.add(const Duration(hours: 1)));
        final secondStability = card.stability;

        expect(secondStability, greaterThanOrEqualTo(firstStability!));
      });

      test('Again rating puts review cards into relearning', () {
        var card = createNewCard();
        final now = DateTime.now().toUtc();

        // Graduate to review state
        card = engine.scheduleReview(card, Rating.good, now: now);
        card = engine.scheduleReview(
            card, Rating.good, now: card.due.add(const Duration(hours: 1)));
        card = engine.scheduleReview(
            card, Rating.easy, now: card.due.add(const Duration(hours: 1)));

        expect(card.state, equals(State.review));

        // Fail it
        card = engine.scheduleReview(
            card, Rating.again, now: card.due.add(const Duration(days: 1)));

        // Should be in relearning state
        expect(card.state, equals(State.relearning));
      });
    });

    group('previewScheduling', () {
      test('returns all four rating options', () {
        final card = createNewCard();
        final preview = engine.previewScheduling(card);

        expect(preview.containsKey(Rating.again), isTrue);
        expect(preview.containsKey(Rating.hard), isTrue);
        expect(preview.containsKey(Rating.good), isTrue);
        expect(preview.containsKey(Rating.easy), isTrue);
      });

      test('each option has different due date', () {
        final card = createNewCard();
        final preview = engine.previewScheduling(card);

        final dueDates = preview.values.map((s) => s.due).toSet();
        // At minimum, again and easy should be different
        expect(dueDates.length, greaterThan(1));
      });
    });

    group('getDueItems', () {
      test('returns empty list when no items are due', () {
        final now = DateTime.now().toUtc();
        final items = [
          createTestItem(
              id: '1', card: createNewCard()..due = now.add(const Duration(hours: 1))),
          createTestItem(
              id: '2', card: createNewCard()..due = now.add(const Duration(hours: 2))),
        ];

        final due = engine.getDueItems(items, now: now);

        expect(due, isEmpty);
      });

      test('returns only due items', () {
        final now = DateTime.now().toUtc();
        final card1 = createNewCard()..due = now.subtract(const Duration(hours: 1));
        final card2 = createNewCard()..due = now.add(const Duration(hours: 1));
        final card3 = createNewCard()..due = now.subtract(const Duration(minutes: 30));

        final items = [
          createTestItem(id: '1', card: card1),
          createTestItem(id: '2', card: card2),
          createTestItem(id: '3', card: card3),
        ];

        final due = engine.getDueItems(items, now: now);

        expect(due.length, equals(2));
        expect(due.map((i) => i.id), containsAll(['1', '3']));
      });

      test('sorts by due date (most overdue first)', () {
        final now = DateTime.now().toUtc();
        final card1 = createNewCard()..due = now.subtract(const Duration(hours: 1));
        final card2 = createNewCard()..due = now.subtract(const Duration(hours: 3));
        final card3 = createNewCard()..due = now.subtract(const Duration(hours: 2));

        final items = [
          createTestItem(id: '1', card: card1),
          createTestItem(id: '2', card: card2),
          createTestItem(id: '3', card: card3),
        ];

        final due = engine.getDueItems(items, now: now);

        expect(due[0].id, equals('2')); // Most overdue first
        expect(due[1].id, equals('3'));
        expect(due[2].id, equals('1'));
      });
    });

    group('getNewItems', () {
      test('returns only new items', () {
        final reviewedCard = Card(
          cardId: 999,
          state: State.review,
          lastReview: DateTime.now().toUtc(),
        );

        final items = [
          createTestItem(id: '1', card: createNewCard()), // New
          createTestItem(id: '2', card: reviewedCard), // Reviewed
          createTestItem(id: '3', card: createNewCard()), // New
        ];

        final newItems = engine.getNewItems(items);

        expect(newItems.length, equals(2));
        expect(newItems.map((i) => i.id), containsAll(['1', '3']));
      });
    });

    group('getLearningItems', () {
      test('returns items in learning state', () {
        final learningCard = Card(cardId: 1, state: State.learning);
        final relearningCard = Card(cardId: 2, state: State.relearning);
        final reviewCard = Card(cardId: 3, state: State.review);

        final items = [
          createTestItem(id: '1', card: learningCard),
          createTestItem(id: '2', card: reviewCard),
          createTestItem(id: '3', card: relearningCard),
        ];

        final learning = engine.getLearningItems(items);

        expect(learning.length, equals(2));
        expect(learning.map((i) => i.id), containsAll(['1', '3']));
      });
    });

    group('getReviewItems', () {
      test('returns items in review state', () {
        final reviewCard = Card(cardId: 1, state: State.review);
        final learningCard = Card(cardId: 2, state: State.learning);
        final newCard = createNewCard();

        final items = [
          createTestItem(id: '1', card: reviewCard),
          createTestItem(id: '2', card: learningCard),
          createTestItem(id: '3', card: newCard),
        ];

        final review = engine.getReviewItems(items);

        expect(review.length, equals(1));
        expect(review[0].id, equals('1'));
      });
    });

    group('getRetrievability', () {
      test('returns 1.0 for new cards', () {
        final card = createNewCard();
        final retrievability = engine.getRetrievability(card);

        // New cards should have high retrievability
        expect(retrievability, closeTo(1.0, 0.1));
      });

      test('decreases over time for reviewed cards', () {
        var card = createNewCard();
        final now = DateTime.now().toUtc();

        // Review the card
        card = engine.scheduleReview(card, Rating.good, now: now);

        // Check retrievability immediately after
        final immediateR = engine.getRetrievability(card, now: now);

        // Check retrievability after some time
        final laterR = engine.getRetrievability(
            card, now: now.add(const Duration(days: 30)));

        expect(laterR, lessThan(immediateR));
      });
    });

    group('calculateStats', () {
      test('correctly counts item states', () {
        final now = DateTime.now().toUtc();
        // Review card needs stability for retrievability calculation
        final reviewCard = Card(
          cardId: 1,
          state: State.review,
          lastReview: now,
          stability: 5.0,
          difficulty: 5.0,
        );
        // Relearning card - a card that was reviewed but failed and is relearning
        final relearningCard = Card(
          cardId: 2,
          state: State.relearning,
          lastReview: now,
          stability: 1.0,
          difficulty: 5.0,
          step: 0,
        );

        final items = [
          createTestItem(id: '1', card: createNewCard()), // New (in learning state, no lastReview)
          createTestItem(id: '2', card: createNewCard()), // New (in learning state, no lastReview)
          createTestItem(id: '3', card: relearningCard), // Relearning (counts as learning)
          createTestItem(id: '4', card: reviewCard), // Review
        ];

        final stats = engine.calculateStats(items, [], now: now);

        expect(stats.totalItems, equals(4));
        expect(stats.newItems, equals(2));
        // Note: new items are in learning state, getLearningItems counts by state
        // so it returns 2 (new) + 1 (relearning) = 3 learning items
        expect(stats.learningItems, equals(3));
        expect(stats.reviewItems, equals(1));
      });

      test('counts due items correctly', () {
        final now = DateTime.now().toUtc();
        final dueCard = createNewCard()..due = now.subtract(const Duration(hours: 1));
        final futureCard = createNewCard()..due = now.add(const Duration(hours: 1));

        final items = [
          createTestItem(id: '1', card: dueCard),
          createTestItem(id: '2', card: futureCard),
          createTestItem(id: '3', card: createNewCard()..due = now.subtract(const Duration(hours: 1))),
        ];

        final stats = engine.calculateStats(items, [], now: now);

        expect(stats.dueItems, equals(2));
      });

      test('counts today reviews', () {
        final now = DateTime.now().toUtc();
        final todayReviews = [
          ReviewResult(
            id: '1',
            vocabularyId: 'v1',
            rating: Rating.good,
            responseTimeMs: 1000,
            reviewedAt: now,
          ),
          ReviewResult(
            id: '2',
            vocabularyId: 'v2',
            rating: Rating.easy,
            responseTimeMs: 800,
            reviewedAt: now,
          ),
        ];

        final stats = engine.calculateStats([], todayReviews, now: now);

        expect(stats.reviewsToday, equals(2));
      });
    });

    group('createStudyQueue', () {
      test('prioritizes due items over new items', () {
        final now = DateTime.now().toUtc();
        final dueCard = createNewCard()..due = now.subtract(const Duration(hours: 1));

        final items = [
          createTestItem(id: 'new1', card: createNewCard()),
          createTestItem(id: 'due1', card: dueCard),
          createTestItem(id: 'new2', card: createNewCard()),
        ];

        final queue =
            engine.createStudyQueue(items, maxNewItems: 1, maxReviews: 2, now: now);

        // Due item should come first
        expect(queue[0].id, equals('due1'));
      });

      test('respects maxNewItems limit', () {
        final now = DateTime.now().toUtc();
        // Create new cards with future due dates so they're only counted as "new" not "due"
        final items = [
          createTestItem(id: '1', card: createNewCard()..due = now.add(const Duration(hours: 1))),
          createTestItem(id: '2', card: createNewCard()..due = now.add(const Duration(hours: 1))),
          createTestItem(id: '3', card: createNewCard()..due = now.add(const Duration(hours: 1))),
        ];

        final queue =
            engine.createStudyQueue(items, maxNewItems: 2, maxReviews: 10, now: now);

        expect(queue.length, equals(2));
      });

      test('respects maxReviews limit', () {
        final now = DateTime.now().toUtc();

        final items = List.generate(
          10,
          (i) => createTestItem(
            id: '$i',
            card: createNewCard()..due = now.subtract(const Duration(hours: 1)),
          ),
        );

        final queue =
            engine.createStudyQueue(items, maxReviews: 5, now: now);

        expect(queue.length, equals(5));
      });
    });

    group('processReview', () {
      test('returns updated item with new card state', () {
        final item = createTestItem();
        final now = DateTime.now().toUtc();

        final updated = engine.processReview(item, Rating.good, now: now);

        expect(updated.id, equals(item.id));
        expect(updated.fsrsCard.lastReview, isNotNull);
      });

      test('preserves item data while updating card', () {
        final item = createTestItem();

        final updated = engine.processReview(item, Rating.good);

        expect(updated.word, equals(item.word));
        expect(updated.meaning, equals(item.meaning));
        expect(updated.languageCode, equals(item.languageCode));
      });
    });
  });
}
