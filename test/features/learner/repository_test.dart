import 'package:flutter_test/flutter_test.dart';
import 'package:langlearn/features/learner/models.dart';
import 'package:langlearn/features/learner/repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  // Initialize FFI for desktop testing
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('LearnerRepository', () {
    late LearnerRepository repository;
    late Database db;

    setUp(() async {
      // Create in-memory database for testing
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE learner_profile (
                id TEXT PRIMARY KEY,
                native_language TEXT NOT NULL,
                interests TEXT,
                daily_goal_minutes INTEGER DEFAULT 15,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE language_progress (
                id TEXT PRIMARY KEY,
                learner_id TEXT NOT NULL,
                language_code TEXT NOT NULL,
                language_name TEXT NOT NULL,
                level TEXT DEFAULT 'beginner',
                total_items_learned INTEGER DEFAULT 0,
                current_streak INTEGER DEFAULT 0,
                total_study_time_seconds INTEGER DEFAULT 0,
                last_study_date TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                UNIQUE(learner_id, language_code)
              )
            ''');
            await db.execute('''
              CREATE TABLE study_session (
                id TEXT PRIMARY KEY,
                learner_id TEXT NOT NULL,
                language_code TEXT NOT NULL,
                started_at TEXT NOT NULL,
                ended_at TEXT,
                items_reviewed INTEGER DEFAULT 0,
                correct_count INTEGER DEFAULT 0
              )
            ''');
          },
        ),
      );

      repository = LearnerRepository(getDatabase: () async => db);
    });

    tearDown(() async {
      await db.close();
    });

    group('saveProfile', () {
      test('saves a new profile', () async {
        final profile = LearnerProfile.create(
          id: 'user-1',
          nativeLanguage: 'en',
          interests: ['travel', 'food'],
          dailyGoalMinutes: 20,
        );

        await repository.saveProfile(profile);

        final retrieved = await repository.getProfile('user-1');
        expect(retrieved, isNotNull);
        expect(retrieved!.nativeLanguage, equals('en'));
        expect(retrieved.interests, equals(['travel', 'food']));
        expect(retrieved.dailyGoalMinutes, equals(20));
      });

      test('updates existing profile', () async {
        final profile = LearnerProfile.create(
          id: 'user-1',
          nativeLanguage: 'en',
        );
        await repository.saveProfile(profile);

        final updated = profile.copyWith(
          nativeLanguage: 'es',
          dailyGoalMinutes: 30,
        );
        await repository.saveProfile(updated);

        final retrieved = await repository.getProfile('user-1');
        expect(retrieved!.nativeLanguage, equals('es'));
        expect(retrieved.dailyGoalMinutes, equals(30));
      });
    });

    group('getProfile', () {
      test('returns null for non-existent profile', () async {
        final profile = await repository.getProfile('non-existent');
        expect(profile, isNull);
      });

      test('includes language progress', () async {
        final profile = LearnerProfile.create(
          id: 'user-1',
          nativeLanguage: 'en',
        );
        await repository.saveProfile(profile);

        final progress = LanguageProgress.create(
          id: 'progress-1',
          learnerId: 'user-1',
          languageCode: 'es',
          languageName: 'Spanish',
        );
        await repository.saveLanguageProgress(progress);

        final retrieved = await repository.getProfile('user-1');
        expect(retrieved!.languages, hasLength(1));
        expect(retrieved.languages[0].languageCode, equals('es'));
      });
    });

    group('deleteProfile', () {
      test('removes profile from database', () async {
        final profile = LearnerProfile.create(
          id: 'user-1',
          nativeLanguage: 'en',
        );
        await repository.saveProfile(profile);

        await repository.deleteProfile('user-1');

        final retrieved = await repository.getProfile('user-1');
        expect(retrieved, isNull);
      });
    });

    group('saveLanguageProgress', () {
      test('saves new language progress', () async {
        final profile = LearnerProfile.create(
          id: 'user-1',
          nativeLanguage: 'en',
        );
        await repository.saveProfile(profile);

        final progress = LanguageProgress.create(
          id: 'progress-1',
          learnerId: 'user-1',
          languageCode: 'es',
          languageName: 'Spanish',
          level: 'intermediate',
        );
        await repository.saveLanguageProgress(progress);

        final retrieved =
            await repository.getLanguageProgressByCode('user-1', 'es');
        expect(retrieved, isNotNull);
        expect(retrieved!.level, equals('intermediate'));
      });

      test('updates existing progress', () async {
        final progress = LanguageProgress.create(
          id: 'progress-1',
          learnerId: 'user-1',
          languageCode: 'es',
          languageName: 'Spanish',
        );
        await repository.saveLanguageProgress(progress);

        final updated = progress.copyWith(
          totalItemsLearned: 50,
          currentStreak: 7,
        );
        await repository.saveLanguageProgress(updated);

        final retrieved =
            await repository.getLanguageProgressByCode('user-1', 'es');
        expect(retrieved!.totalItemsLearned, equals(50));
        expect(retrieved.currentStreak, equals(7));
      });
    });

    group('saveSession', () {
      test('saves a study session', () async {
        final session = StudySession.start(
          id: 'session-1',
          learnerId: 'user-1',
          languageCode: 'es',
        );
        await repository.saveSession(session);

        final sessions = await repository.getSessions('user-1');
        expect(sessions, hasLength(1));
        expect(sessions[0].id, equals('session-1'));
      });

      test('updates session with review data', () async {
        final session = StudySession.start(
          id: 'session-1',
          learnerId: 'user-1',
          languageCode: 'es',
        );
        await repository.saveSession(session);

        final updated = session.addReview(correct: true).addReview(correct: false).end();
        await repository.saveSession(updated);

        final sessions = await repository.getSessions('user-1');
        expect(sessions[0].itemsReviewed, equals(2));
        expect(sessions[0].correctCount, equals(1));
        expect(sessions[0].endedAt, isNotNull);
      });
    });

    group('getSessions', () {
      test('filters by language code', () async {
        await repository.saveSession(StudySession.start(
          id: 'session-1',
          learnerId: 'user-1',
          languageCode: 'es',
        ));
        await repository.saveSession(StudySession.start(
          id: 'session-2',
          learnerId: 'user-1',
          languageCode: 'fr',
        ));

        final esSessions =
            await repository.getSessions('user-1', languageCode: 'es');
        expect(esSessions, hasLength(1));
        expect(esSessions[0].languageCode, equals('es'));
      });

      test('limits results', () async {
        for (int i = 0; i < 5; i++) {
          await repository.saveSession(StudySession.start(
            id: 'session-$i',
            learnerId: 'user-1',
            languageCode: 'es',
          ));
        }

        final sessions = await repository.getSessions('user-1', limit: 3);
        expect(sessions, hasLength(3));
      });

      test('orders by start date descending', () async {
        final now = DateTime.now();

        await repository.saveSession(StudySession(
          id: 'old',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now.subtract(const Duration(days: 2)),
        ));
        await repository.saveSession(StudySession(
          id: 'new',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now,
        ));

        final sessions = await repository.getSessions('user-1');
        expect(sessions[0].id, equals('new'));
        expect(sessions[1].id, equals('old'));
      });
    });

    group('calculateStreak', () {
      test('returns 0 for no sessions', () async {
        final streak = await repository.calculateStreak('user-1');
        expect(streak, equals(0));
      });

      test('counts consecutive days', () async {
        final now = DateTime.now();

        for (int i = 0; i < 3; i++) {
          await repository.saveSession(StudySession(
            id: 'session-$i',
            learnerId: 'user-1',
            languageCode: 'es',
            startedAt: now.subtract(Duration(days: i)),
          ));
        }

        final streak = await repository.calculateStreak('user-1');
        expect(streak, equals(3));
      });

      test('breaks on missing days', () async {
        final now = DateTime.now();

        // Today and yesterday
        await repository.saveSession(StudySession(
          id: 'session-0',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now,
        ));
        await repository.saveSession(StudySession(
          id: 'session-1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now.subtract(const Duration(days: 1)),
        ));
        // Skip day 2
        await repository.saveSession(StudySession(
          id: 'session-3',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now.subtract(const Duration(days: 3)),
        ));

        final streak = await repository.calculateStreak('user-1');
        expect(streak, equals(2)); // Only today and yesterday
      });
    });

    group('getStudyStats', () {
      test('calculates stats for time period', () async {
        final now = DateTime.now();
        final from = now.subtract(const Duration(days: 7));
        final to = now;

        await repository.saveSession(StudySession(
          id: 'session-1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now.subtract(const Duration(days: 1)),
          itemsReviewed: 20,
          correctCount: 18,
        ));
        await repository.saveSession(StudySession(
          id: 'session-2',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now.subtract(const Duration(days: 2)),
          itemsReviewed: 15,
          correctCount: 12,
        ));

        final stats = await repository.getStudyStats(
          'user-1',
          from: from,
          to: to,
        );

        expect(stats['sessionCount'], equals(2));
        expect(stats['totalItems'], equals(35));
        expect(stats['totalCorrect'], equals(30));
        expect(stats['accuracy'], closeTo(85.7, 0.1));
      });

      test('filters by language code', () async {
        final now = DateTime.now();

        await repository.saveSession(StudySession(
          id: 'session-1',
          learnerId: 'user-1',
          languageCode: 'es',
          startedAt: now,
          itemsReviewed: 10,
          correctCount: 8,
        ));
        await repository.saveSession(StudySession(
          id: 'session-2',
          learnerId: 'user-1',
          languageCode: 'fr',
          startedAt: now,
          itemsReviewed: 5,
          correctCount: 5,
        ));

        final stats = await repository.getStudyStats(
          'user-1',
          from: now.subtract(const Duration(days: 1)),
          to: now.add(const Duration(days: 1)),
          languageCode: 'es',
        );

        expect(stats['totalItems'], equals(10));
      });
    });
  });
}
