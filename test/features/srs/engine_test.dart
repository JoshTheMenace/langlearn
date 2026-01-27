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
        fsrsCard: card ?? Card(),
      );
    }

    group('scheduleReview', () {
      test('schedules new card after first review', () {
        final card = Card();
        final now = DateTime.now();

        final newCard = engine.scheduleReview(card, Rating.good, now: now);

        expect(newCard.state, isNot(State.newState));
        expect(newCard.due.isAfter(now), isTrue);
        expect(newCard.reps, equals(1));
      });

      test('different ratings produce different intervals', () {
        final card = Card();
        final now = DateTime.now();

        final againCard = engine.scheduleReview(card, Rating.again, now: now);
        final hardCard = engine.scheduleReview(card, Rating.hard, now: now);
        final goodCard = engine.scheduleReview(card, Rating.good, now: now);
        final easyCard = engine.scheduleReview(card, Rating.easy, now: now);

        // Easy should have longest interval, Again shortest
        expect(easyCard.scheduledDays, greaterThanOrEqualTo(goodCard.scheduledDays));
        expect(goodCard.scheduledDays, greaterThanOrEqualTo(hardCard.scheduledDays));
      });

      test('correct review increases stability', () {
        var card = Card();
        final now = DateTime.now();

        // Do a few good reviews
        card = engine.scheduleReview(card, Rating.good, now: now);
        final firstStability = card.stability;

        card = engine.scheduleReview(
            card, Rating.good, now: now.add(Duration(days: card.scheduledDays)));
        final secondStability = card.stability;

        expect(secondStability, greaterThan(firstStability));
      });

      test('Again rating increases lapses for review cards', () {
        var card = Card();
        final now = DateTime.now();

        // Graduate to review state
        card = engine.scheduleReview(card, Rating.good, now: now);
        card = engine.scheduleReview(
            card, Rating.good, now: now.add(Duration(days: 1)));
        card = engine.scheduleReview(
            card, Rating.good, now: now.add(Duration(days: 3)));

        expect(card.state, equals(State.review));
        final lapsesBefore = card.lapses;

        // Fail it
        card = engine.scheduleReview(
            card, Rating.again, now: now.add(Duration(days: 10)));

        expect(card.lapses, equals(lapsesBefore + 1));
      });
    });

    group('previewScheduling', () {
      test('returns all four rating options', () {
        final card = Card();
        final preview = engine.previewScheduling(card);

        expect(preview.containsKey(Rating.again), isTrue);
        expect(preview.containsKey(Rating.hard), isTrue);
        expect(preview.containsKey(Rating.good), isTrue);
        expect(preview.containsKey(Rating.easy), isTrue);
      });

      test('each option has different due date', () {
        final card = Card();
        final preview = engine.previewScheduling(card);

        final dueDates = preview.values.map((s) => s.card.due).toSet();
        // At minimum, again and easy should be different
        expect(dueDates.length, greaterThan(1));
      });
    });

    group('getDueItems', () {
      test('returns empty list when no items are due', () {
        final now = DateTime.now();
        final items = [
          createTestItem(
              id: '1', card: Card()..due = now.add(Duration(hours: 1))),
          createTestItem(
              id: '2', card: Card()..due = now.add(Duration(hours: 2))),
        ];

        final due = engine.getDueItems(items, now: now);

        expect(due, isEmpty);
      });

      test('returns only due items', () {
        final now = DateTime.now();
        final items = [
          createTestItem(
              id: '1', card: Card()..due = now.subtract(Duration(hours: 1))),
          createTestItem(
              id: '2', card: Card()..due = now.add(Duration(hours: 1))),
          createTestItem(
              id: '3', card: Card()..due = now.subtract(Duration(minutes: 30))),
        ];

        final due = engine.getDueItems(items, now: now);

        expect(due.length, equals(2));
        expect(due.map((i) => i.id), containsAll(['1', '3']));
      });

      test('sorts by due date (most overdue first)', () {
        final now = DateTime.now();
        final items = [
          createTestItem(
              id: '1', card: Card()..due = now.subtract(Duration(hours: 1))),
          createTestItem(
              id: '2', card: Card()..due = now.subtract(Duration(hours: 3))),
          createTestItem(
              id: '3', card: Card()..due = now.subtract(Duration(hours: 2))),
        ];

        final due = engine.getDueItems(items, now: now);

        expect(due[0].id, equals('2')); // Most overdue first
        expect(due[1].id, equals('3'));
        expect(due[2].id, equals('1'));
      });
    });

    group('getNewItems', () {
      test('returns only new items', () {
        final now = DateTime.now();
        final reviewedCard = Card()
          ..state = State.review
          ..reps = 3;

        final items = [
          createTestItem(id: '1', card: Card()), // New
          createTestItem(id: '2', card: reviewedCard), // Reviewed
          createTestItem(id: '3', card: Card()), // New
        ];

        final newItems = engine.getNewItems(items);

        expect(newItems.length, equals(2));
        expect(newItems.map((i) => i.id), containsAll(['1', '3']));
      });
    });

    group('getLearningItems', () {
      test('returns items in learning state', () {
        final learningCard = Card()..state = State.learning;
        final relearningCard = Card()..state = State.relearning;
        final reviewCard = Card()..state = State.review;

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
        final reviewCard = Card()..state = State.review;
        final learningCard = Card()..state = State.learning;
        final newCard = Card();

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
        final card = Card();
        final retrievability = engine.getRetrievability(card);

        // New cards should have high retrievability
        expect(retrievability, closeTo(1.0, 0.1));
      });

      test('decreases over time for reviewed cards', () {
        var card = Card();
        final now = DateTime.now();

        // Review the card
        card = engine.scheduleReview(card, Rating.good, now: now);

        // Check retrievability immediately after
        final immediateR = engine.getRetrievability(card, now: now);

        // Check retrievability after some time
        final laterR = engine.getRetrievability(
            card, now: now.add(Duration(days: card.scheduledDays * 2)));

        expect(laterR, lessThan(immediateR));
      });
    });

    group('calculateStats', () {
      test('correctly counts item states', () {
        final reviewCard = Card()..state = State.review;
        final learningCard = Card()..state = State.learning;
        final now = DateTime.now();

        final items = [
          createTestItem(id: '1', card: Card()), // New
          createTestItem(id: '2', card: Card()), // New
          createTestItem(id: '3', card: learningCard),
          createTestItem(id: '4', card: reviewCard),
        ];

        final stats = engine.calculateStats(items, [], now: now);

        expect(stats.totalItems, equals(4));
        expect(stats.newItems, equals(2));
        expect(stats.learningItems, equals(1));
        expect(stats.reviewItems, equals(1));
      });

      test('counts due items correctly', () {
        final now = DateTime.now();
        final dueCard = Card()..due = now.subtract(Duration(hours: 1));
        final futureCard = Card()..due = now.add(Duration(hours: 1));

        final items = [
          createTestItem(id: '1', card: dueCard),
          createTestItem(id: '2', card: futureCard),
          createTestItem(id: '3', card: dueCard),
        ];

        final stats = engine.calculateStats(items, [], now: now);

        expect(stats.dueItems, equals(2));
      });

      test('counts today reviews', () {
        final now = DateTime.now();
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
        final now = DateTime.now();
        final dueCard = Card()..due = now.subtract(Duration(hours: 1));

        final items = [
          createTestItem(id: 'new1', card: Card()),
          createTestItem(id: 'due1', card: dueCard),
          createTestItem(id: 'new2', card: Card()),
        ];

        final queue =
            engine.createStudyQueue(items, maxNewItems: 1, maxReviews: 2, now: now);

        // Due item should come first
        expect(queue[0].id, equals('due1'));
      });

      test('respects maxNewItems limit', () {
        final items = [
          createTestItem(id: '1', card: Card()),
          createTestItem(id: '2', card: Card()),
          createTestItem(id: '3', card: Card()),
        ];

        final queue =
            engine.createStudyQueue(items, maxNewItems: 2, maxReviews: 10);

        expect(queue.length, equals(2));
      });

      test('respects maxReviews limit', () {
        final now = DateTime.now();
        final dueCard = Card()..due = now.subtract(Duration(hours: 1));

        final items = List.generate(
          10,
          (i) => createTestItem(id: '$i', card: dueCard),
        );

        final queue =
            engine.createStudyQueue(items, maxReviews: 5, now: now);

        expect(queue.length, equals(5));
      });
    });

    group('processReview', () {
      test('returns updated item with new card state', () {
        final item = createTestItem();
        final now = DateTime.now();

        final updated = engine.processReview(item, Rating.good, now: now);

        expect(updated.id, equals(item.id));
        expect(updated.fsrsCard.reps, equals(1));
        expect(updated.fsrsCard.state, isNot(State.newState));
      });

      test('preserves item data while updating card', () {
        final item = createTestItem();
        item.copyWithCard(item.fsrsCard); // Ensure immutability

        final updated = engine.processReview(item, Rating.good);

        expect(updated.word, equals(item.word));
        expect(updated.meaning, equals(item.meaning));
        expect(updated.languageCode, equals(item.languageCode));
      });
    });
  });
}
