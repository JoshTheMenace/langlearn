import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/features/context/service.dart';
import 'package:langlearn/features/learner/models.dart';

void main() {
  group('ContextService', () {
    late ContextService service;
    late LearnerProfile profile;

    setUp(() {
      service = ContextService();
      profile = LearnerProfile.create(
        id: 'user-1',
        nativeLanguage: 'en',
        dailyGoalMinutes: 15,
      );
    });

    StudySession createSession({
      required String id,
      required DateTime startedAt,
      DateTime? endedAt,
      int itemsReviewed = 20,
      int correctCount = 16,
    }) {
      return StudySession(
        id: id,
        learnerId: 'user-1',
        languageCode: 'es',
        startedAt: startedAt,
        endedAt: endedAt ?? startedAt.add(const Duration(minutes: 15)),
        itemsReviewed: itemsReviewed,
        correctCount: correctCount,
      );
    }

    group('getRecommendation', () {
      test('returns default values for empty history', () {
        final recommendation = service.getRecommendation(profile, []);

        expect(recommendation.optimalTime, equals('anytime'));
        expect(recommendation.recommendedDurationMinutes, equals(15));
        expect(recommendation.streakDays, equals(0));
        expect(recommendation.motivationalMessage, isNotEmpty);
      });

      test('uses provided streak and due items', () {
        final recommendation = service.getRecommendation(
          profile,
          [],
          currentStreak: 7,
          itemsDue: 25,
        );

        expect(recommendation.streakDays, equals(7));
        expect(recommendation.itemsDue, equals(25));
      });
    });

    group('detectBestStudyTime', () {
      test('detects morning as best time', () {
        final morningHistory = List.generate(
          5,
          (i) => createSession(
            id: 'm$i',
            startedAt: DateTime(2024, 1, 1, 8, 0), // 8 AM
            itemsReviewed: 20,
            correctCount: 18, // 90% accuracy
          ),
        );

        final eveningHistory = List.generate(
          5,
          (i) => createSession(
            id: 'e$i',
            startedAt: DateTime(2024, 1, 1, 20, 0), // 8 PM
            itemsReviewed: 20,
            correctCount: 14, // 70% accuracy
          ),
        );

        final recommendation = service.getRecommendation(
          profile,
          [...morningHistory, ...eveningHistory],
        );

        expect(recommendation.optimalTime, equals('morning'));
      });

      test('detects afternoon as best time', () {
        final afternoonHistory = List.generate(
          5,
          (i) => createSession(
            id: 'a$i',
            startedAt: DateTime(2024, 1, 1, 14, 0), // 2 PM
            itemsReviewed: 20,
            correctCount: 19, // 95% accuracy
          ),
        );

        final morningHistory = List.generate(
          5,
          (i) => createSession(
            id: 'm$i',
            startedAt: DateTime(2024, 1, 1, 9, 0), // 9 AM
            itemsReviewed: 20,
            correctCount: 15, // 75% accuracy
          ),
        );

        final recommendation = service.getRecommendation(
          profile,
          [...afternoonHistory, ...morningHistory],
        );

        expect(recommendation.optimalTime, equals('afternoon'));
      });

      test('returns anytime when not enough data', () {
        final history = [
          createSession(
            id: '1',
            startedAt: DateTime(2024, 1, 1, 10, 0),
          ),
        ];

        final recommendation = service.getRecommendation(profile, history);

        expect(recommendation.optimalTime, equals('anytime'));
      });
    });

    group('recommendedDuration', () {
      test('increases based on average session length', () {
        final history = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime(2024, 1, 1, 10, 0),
            endedAt: DateTime(2024, 1, 1, 10, 20), // 20 minutes
          ),
        );

        final recommendation = service.getRecommendation(profile, history);

        // Should recommend average + 5, capped at 30
        expect(recommendation.recommendedDurationMinutes, inInclusiveRange(20, 30));
      });

      test('caps at 30 minutes', () {
        final history = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime(2024, 1, 1, 10, 0),
            endedAt: DateTime(2024, 1, 1, 10, 45), // 45 minutes
          ),
        );

        final recommendation = service.getRecommendation(profile, history);

        expect(recommendation.recommendedDurationMinutes, lessThanOrEqualTo(30));
      });

      test('has minimum of 5 minutes', () {
        final history = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime(2024, 1, 1, 10, 0),
            endedAt: DateTime(2024, 1, 1, 10, 2), // 2 minutes
          ),
        );

        final recommendation = service.getRecommendation(profile, history);

        expect(recommendation.recommendedDurationMinutes, greaterThanOrEqualTo(5));
      });
    });

    group('motivationalMessage', () {
      test('returns starter message for no streak', () {
        final recommendation = service.getRecommendation(
          profile,
          [],
          currentStreak: 0,
        );

        expect(recommendation.motivationalMessage.toLowerCase(),
            contains('start'));
      });

      test('returns encouraging message for small streak', () {
        final recommendation = service.getRecommendation(
          profile,
          [],
          currentStreak: 3,
        );

        expect(recommendation.motivationalMessage, contains('3'));
      });

      test('returns excited message for week streak', () {
        final recommendation = service.getRecommendation(
          profile,
          [],
          currentStreak: 7,
        );

        expect(recommendation.motivationalMessage.toLowerCase(),
            anyOf(contains('fire'), contains('amazing')));
      });

      test('returns legendary message for 100+ streak', () {
        final recommendation = service.getRecommendation(
          profile,
          [],
          currentStreak: 100,
        );

        expect(recommendation.motivationalMessage.toLowerCase(),
            contains('legendary'));
      });
    });

    group('getOptimalNewCardsPerDay', () {
      test('returns default for empty history', () {
        final optimal = service.getOptimalNewCardsPerDay([]);
        expect(optimal, equals(20));
      });

      test('increases for high accuracy', () {
        final sessions = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime.now(),
            itemsReviewed: 20,
            correctCount: 19, // 95% accuracy
          ),
        );

        final optimal = service.getOptimalNewCardsPerDay(sessions);
        expect(optimal, greaterThan(20));
      });

      test('decreases for low accuracy', () {
        final sessions = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime.now(),
            itemsReviewed: 20,
            correctCount: 12, // 60% accuracy
          ),
        );

        final optimal = service.getOptimalNewCardsPerDay(sessions);
        expect(optimal, lessThan(20));
      });

      test('respects min and max limits', () {
        // Very low accuracy
        final lowAccuracySessions = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime.now(),
            itemsReviewed: 20,
            correctCount: 5,
          ),
        );

        final minOptimal = service.getOptimalNewCardsPerDay(lowAccuracySessions);
        expect(minOptimal, greaterThanOrEqualTo(5));

        // Very high accuracy
        final highAccuracySessions = List.generate(
          5,
          (i) => createSession(
            id: '$i',
            startedAt: DateTime.now(),
            itemsReviewed: 20,
            correctCount: 20,
          ),
        );

        final maxOptimal = service.getOptimalNewCardsPerDay(highAccuracySessions);
        expect(maxOptimal, lessThanOrEqualTo(50));
      });
    });

    group('shouldTakeBreak', () {
      test('returns true after max minutes', () {
        final session = StudySession(
          id: '1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: DateTime.now().subtract(const Duration(minutes: 35)),
        );

        final shouldBreak = service.shouldTakeBreak(session, maxMinutes: 30);
        expect(shouldBreak, isTrue);
      });

      test('returns true after max items', () {
        final session = StudySession(
          id: '1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: DateTime.now(),
          itemsReviewed: 110,
        );

        final shouldBreak = service.shouldTakeBreak(session, maxItems: 100);
        expect(shouldBreak, isTrue);
      });

      test('returns false within limits', () {
        final session = StudySession(
          id: '1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: DateTime.now().subtract(const Duration(minutes: 10)),
          itemsReviewed: 30,
        );

        final shouldBreak = service.shouldTakeBreak(session);
        expect(shouldBreak, isFalse);
      });
    });

    group('getSessionSummary', () {
      test('returns complete summary', () {
        final session = StudySession(
          id: '1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: DateTime.now().subtract(const Duration(minutes: 15)),
          endedAt: DateTime.now(),
          itemsReviewed: 20,
          correctCount: 18,
        );

        final summary = service.getSessionSummary(session);

        expect(summary['itemsReviewed'], equals(20));
        expect(summary['correctCount'], equals(18));
        expect(summary['accuracy'], equals(90.0));
        expect(summary['rating'], equals('excellent'));
      });

      test('rates sessions correctly', () {
        // Excellent (90%+)
        var session = createSession(
          id: '1',
          startedAt: DateTime.now(),
          itemsReviewed: 20,
          correctCount: 19,
        );
        expect(service.getSessionSummary(session)['rating'], equals('excellent'));

        // Good (80-89%)
        session = createSession(
          id: '2',
          startedAt: DateTime.now(),
          itemsReviewed: 20,
          correctCount: 17,
        );
        expect(service.getSessionSummary(session)['rating'], equals('good'));

        // Fair (70-79%)
        session = createSession(
          id: '3',
          startedAt: DateTime.now(),
          itemsReviewed: 20,
          correctCount: 14,
        );
        expect(service.getSessionSummary(session)['rating'], equals('fair'));

        // Needs practice (<70%)
        session = createSession(
          id: '4',
          startedAt: DateTime.now(),
          itemsReviewed: 20,
          correctCount: 10,
        );
        expect(service.getSessionSummary(session)['rating'], equals('needs_practice'));
      });

      test('marks incomplete sessions', () {
        final session = createSession(
          id: '1',
          startedAt: DateTime.now(),
          itemsReviewed: 3,
          correctCount: 3,
        );

        expect(service.getSessionSummary(session)['rating'], equals('incomplete'));
      });
    });
  });
}
