import 'package:sqflite/sqflite.dart';

import '../../core/database/database.dart';
import 'models.dart';

/// Repository for learner data persistence.
class LearnerRepository {
  final Future<Database> Function() _getDatabase;

  LearnerRepository({Future<Database> Function()? getDatabase})
      : _getDatabase = getDatabase ?? (() => AppDatabase.instance.database);

  /// Create or update a learner profile.
  Future<void> saveProfile(LearnerProfile profile) async {
    final db = await _getDatabase();
    await db.insert(
      'learner_profile',
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get a learner profile by ID.
  Future<LearnerProfile?> getProfile(String id) async {
    final db = await _getDatabase();

    final results = await db.query(
      'learner_profile',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (results.isEmpty) return null;

    // Get associated language progress
    final languages = await getLanguageProgress(id);

    return LearnerProfile.fromMap(results.first, languages: languages);
  }

  /// Delete a learner profile.
  Future<void> deleteProfile(String id) async {
    final db = await _getDatabase();
    await db.delete('learner_profile', where: 'id = ?', whereArgs: [id]);
  }

  /// Save or update language progress.
  Future<void> saveLanguageProgress(LanguageProgress progress) async {
    final db = await _getDatabase();
    await db.insert(
      'language_progress',
      progress.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get all language progress for a learner.
  Future<List<LanguageProgress>> getLanguageProgress(String learnerId) async {
    final db = await _getDatabase();

    final results = await db.query(
      'language_progress',
      where: 'learner_id = ?',
      whereArgs: [learnerId],
    );

    return results.map((r) => LanguageProgress.fromMap(r)).toList();
  }

  /// Get progress for a specific language.
  Future<LanguageProgress?> getLanguageProgressByCode(
    String learnerId,
    String languageCode,
  ) async {
    final db = await _getDatabase();

    final results = await db.query(
      'language_progress',
      where: 'learner_id = ? AND language_code = ?',
      whereArgs: [learnerId, languageCode],
    );

    if (results.isEmpty) return null;
    return LanguageProgress.fromMap(results.first);
  }

  /// Save a study session.
  Future<void> saveSession(StudySession session) async {
    final db = await _getDatabase();
    await db.insert(
      'study_session',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get all sessions for a learner.
  Future<List<StudySession>> getSessions(
    String learnerId, {
    String? languageCode,
    DateTime? after,
    int? limit,
  }) async {
    final db = await _getDatabase();

    String where = 'learner_id = ?';
    final whereArgs = <dynamic>[learnerId];

    if (languageCode != null) {
      where += ' AND language_code = ?';
      whereArgs.add(languageCode);
    }

    if (after != null) {
      where += ' AND started_at > ?';
      whereArgs.add(after.toIso8601String());
    }

    final results = await db.query(
      'study_session',
      where: where,
      whereArgs: whereArgs,
      orderBy: 'started_at DESC',
      limit: limit,
    );

    return results.map((r) => StudySession.fromMap(r)).toList();
  }

  /// Get sessions for today.
  Future<List<StudySession>> getTodaySessions(String learnerId) async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    return getSessions(learnerId, after: startOfDay);
  }

  /// Calculate the current streak for a learner.
  Future<int> calculateStreak(String learnerId) async {
    final db = await _getDatabase();

    // Get all sessions ordered by date
    final results = await db.rawQuery('''
      SELECT DATE(started_at) as study_date
      FROM study_session
      WHERE learner_id = ?
      GROUP BY DATE(started_at)
      ORDER BY study_date DESC
    ''', [learnerId]);

    if (results.isEmpty) return 0;

    int streak = 0;
    DateTime expectedDate = DateTime.now();
    expectedDate = DateTime(expectedDate.year, expectedDate.month, expectedDate.day);

    for (final row in results) {
      final studyDateStr = row['study_date'] as String;
      final studyDate = DateTime.parse(studyDateStr);

      // Check if this date is today or the expected consecutive day
      final diff = expectedDate.difference(studyDate).inDays;

      if (diff == 0 || diff == 1) {
        streak++;
        expectedDate = studyDate.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    return streak;
  }

  /// Update streak for a learner after a study session.
  Future<void> updateStreak(String learnerId, String languageCode) async {
    final streak = await calculateStreak(learnerId);
    final progress = await getLanguageProgressByCode(learnerId, languageCode);

    if (progress != null) {
      await saveLanguageProgress(progress.copyWith(
        currentStreak: streak,
        lastStudyDate: DateTime.now(),
      ));
    }
  }

  /// Get total study time for a learner.
  Future<Duration> getTotalStudyTime(
    String learnerId, {
    String? languageCode,
  }) async {
    final sessions = await getSessions(learnerId, languageCode: languageCode);

    int totalSeconds = 0;
    for (final session in sessions) {
      if (session.endedAt != null) {
        totalSeconds += session.duration.inSeconds;
      }
    }

    return Duration(seconds: totalSeconds);
  }

  /// Get study statistics for a time period.
  Future<Map<String, dynamic>> getStudyStats(
    String learnerId, {
    required DateTime from,
    required DateTime to,
    String? languageCode,
  }) async {
    final db = await _getDatabase();

    String where = 'learner_id = ? AND started_at >= ? AND started_at <= ?';
    final whereArgs = <dynamic>[
      learnerId,
      from.toIso8601String(),
      to.toIso8601String(),
    ];

    if (languageCode != null) {
      where += ' AND language_code = ?';
      whereArgs.add(languageCode);
    }

    final results = await db.rawQuery('''
      SELECT
        COUNT(*) as session_count,
        SUM(items_reviewed) as total_items,
        SUM(correct_count) as total_correct
      FROM study_session
      WHERE $where
    ''', whereArgs);

    if (results.isEmpty) {
      return {
        'sessionCount': 0,
        'totalItems': 0,
        'totalCorrect': 0,
        'accuracy': 0.0,
      };
    }

    final row = results.first;
    final totalItems = row['total_items'] as int? ?? 0;
    final totalCorrect = row['total_correct'] as int? ?? 0;

    return {
      'sessionCount': row['session_count'] as int? ?? 0,
      'totalItems': totalItems,
      'totalCorrect': totalCorrect,
      'accuracy': totalItems > 0 ? (totalCorrect / totalItems) * 100 : 0.0,
    };
  }
}
