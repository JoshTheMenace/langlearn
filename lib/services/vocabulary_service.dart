import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/database/database.dart';
import '../features/srs/models.dart';

/// Raw vocabulary item from JSON.
class VocabularyData {
  final String word;
  final String? reading;
  final String meaning;
  final String? example;
  final String level;

  VocabularyData({
    required this.word,
    this.reading,
    required this.meaning,
    this.example,
    this.level = 'beginner',
  });

  factory VocabularyData.fromJson(Map<String, dynamic> json) {
    return VocabularyData(
      word: json['word'] as String,
      reading: json['reading'] as String?,
      meaning: json['meaning'] as String,
      example: json['example'] as String?,
      level: json['level'] as String? ?? 'beginner',
    );
  }
}

/// Service for loading and managing vocabulary data.
class VocabularyService {
  final Future<Database> Function() _getDatabase;
  final _uuid = const Uuid();

  /// Available language packs
  static const Map<String, LanguageInfo> availableLanguages = {
    'es': LanguageInfo(
      code: 'es',
      name: 'Spanish',
      nativeName: 'Español',
      assetPath: 'assets/vocab/es_basic.json',
    ),
    'ja': LanguageInfo(
      code: 'ja',
      name: 'Japanese',
      nativeName: '日本語',
      assetPath: 'assets/vocab/ja_basic.json',
    ),
    'fr': LanguageInfo(
      code: 'fr',
      name: 'French',
      nativeName: 'Français',
      assetPath: null, // Not yet available
    ),
    'de': LanguageInfo(
      code: 'de',
      name: 'German',
      nativeName: 'Deutsch',
      assetPath: null,
    ),
    'ko': LanguageInfo(
      code: 'ko',
      name: 'Korean',
      nativeName: '한국어',
      assetPath: null,
    ),
    'zh': LanguageInfo(
      code: 'zh',
      name: 'Chinese (Mandarin)',
      nativeName: '中文',
      assetPath: null,
    ),
    'it': LanguageInfo(
      code: 'it',
      name: 'Italian',
      nativeName: 'Italiano',
      assetPath: null,
    ),
    'pt': LanguageInfo(
      code: 'pt',
      name: 'Portuguese',
      nativeName: 'Português',
      assetPath: null,
    ),
  };

  VocabularyService({Future<Database> Function()? getDatabase})
      : _getDatabase = getDatabase ?? (() => AppDatabase.instance.database);

  /// Load vocabulary pack from assets for a language.
  Future<List<VocabularyData>> loadVocabularyFromAsset(
      String languageCode) async {
    final langInfo = availableLanguages[languageCode];
    if (langInfo == null || langInfo.assetPath == null) {
      throw Exception('Vocabulary pack not available for $languageCode');
    }

    final jsonString = await rootBundle.loadString(langInfo.assetPath!);
    final List<dynamic> jsonList = jsonDecode(jsonString);

    return jsonList
        .map((json) => VocabularyData.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Import vocabulary into the database.
  Future<int> importVocabulary(
    String languageCode,
    List<VocabularyData> vocabulary,
  ) async {
    final db = await _getDatabase();
    int imported = 0;

    for (final vocab in vocabulary) {
      final id = _uuid.v4();
      final now = DateTime.now();

      // Insert vocabulary item
      await db.insert(
        'vocabulary',
        {
          'id': id,
          'word': vocab.word,
          'reading': vocab.reading,
          'meaning': vocab.meaning,
          'example_sentence': vocab.example,
          'language_code': languageCode,
          'level': vocab.level,
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      // Insert initial card state
      final card = VocabularyItem.create(
        id: id,
        word: vocab.word,
        meaning: vocab.meaning,
        languageCode: languageCode,
      );
      await db.insert(
        'card_state',
        card.cardToMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      imported++;
    }

    return imported;
  }

  /// Load vocabulary from assets and import into database.
  Future<int> loadAndImportLanguage(String languageCode) async {
    final vocabulary = await loadVocabularyFromAsset(languageCode);
    return importVocabulary(languageCode, vocabulary);
  }

  /// Get all vocabulary items for a language.
  /// Uses a single JOIN query instead of N+1 queries for performance.
  Future<List<VocabularyItem>> getVocabulary(String languageCode) async {
    final db = await _getDatabase();

    // Single JOIN query to get vocabulary with card state
    final results = await db.rawQuery('''
      SELECT
        v.id, v.word, v.reading, v.meaning, v.example_sentence,
        v.language_code, v.level, v.created_at, v.updated_at,
        cs.card_id, cs.due, cs.stability, cs.difficulty, cs.step,
        cs.state, cs.last_review
      FROM vocabulary v
      LEFT JOIN card_state cs ON v.id = cs.vocabulary_id
      WHERE v.language_code = ?
    ''', [languageCode]);

    return results.map((row) {
      // Split the row into vocabulary and card state parts
      final vocabMap = {
        'id': row['id'],
        'word': row['word'],
        'reading': row['reading'],
        'meaning': row['meaning'],
        'example_sentence': row['example_sentence'],
        'language_code': row['language_code'],
        'level': row['level'],
        'created_at': row['created_at'],
        'updated_at': row['updated_at'],
      };

      // Card state may be null if LEFT JOIN found no match
      Map<String, dynamic>? cardMap;
      if (row['due'] != null) {
        cardMap = {
          'vocabulary_id': row['id'],
          'card_id': row['card_id'],
          'due': row['due'],
          'stability': row['stability'],
          'difficulty': row['difficulty'],
          'step': row['step'],
          'state': row['state'],
          'last_review': row['last_review'],
        };
      }

      return VocabularyItem.fromMap(vocabMap, cardMap);
    }).toList();
  }

  /// Get a single vocabulary item by ID.
  Future<VocabularyItem?> getVocabularyItem(String id) async {
    final db = await _getDatabase();

    final vocabResults = await db.query(
      'vocabulary',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (vocabResults.isEmpty) return null;

    final cardResults = await db.query(
      'card_state',
      where: 'vocabulary_id = ?',
      whereArgs: [id],
    );

    return VocabularyItem.fromMap(
      vocabResults.first,
      cardResults.isNotEmpty ? cardResults.first : null,
    );
  }

  /// Update vocabulary item's card state after review.
  Future<void> updateCardState(VocabularyItem item) async {
    final db = await _getDatabase();

    // Use cardToUpdateMap to exclude vocabulary_id from update values
    final rowsUpdated = await db.update(
      'card_state',
      item.cardToUpdateMap(),
      where: 'vocabulary_id = ?',
      whereArgs: [item.id],
    );

    // If no rows were updated, the card_state might not exist - insert it
    if (rowsUpdated == 0) {
      await db.insert(
        'card_state',
        item.cardToMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await db.update(
      'vocabulary',
      {'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  /// Get count of vocabulary items for a language.
  Future<int> getVocabularyCount(String languageCode) async {
    final db = await _getDatabase();

    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM vocabulary WHERE language_code = ?',
      [languageCode],
    );

    return result.first['count'] as int? ?? 0;
  }

  /// Check if a language has been imported.
  Future<bool> isLanguageImported(String languageCode) async {
    final count = await getVocabularyCount(languageCode);
    return count > 0;
  }

  /// Delete all vocabulary for a language.
  /// Uses a single subquery instead of N+1 queries for performance.
  Future<void> deleteLanguageVocabulary(String languageCode) async {
    final db = await _getDatabase();

    // Delete card states using subquery (single query instead of N+1)
    await db.rawDelete('''
      DELETE FROM card_state
      WHERE vocabulary_id IN (
        SELECT id FROM vocabulary WHERE language_code = ?
      )
    ''', [languageCode]);

    // Delete vocabulary
    await db.delete(
      'vocabulary',
      where: 'language_code = ?',
      whereArgs: [languageCode],
    );
  }

  /// Get known vocabulary words (for AI sentence generation).
  Future<List<String>> getKnownVocabulary(
    String languageCode, {
    int limit = 50,
  }) async {
    final db = await _getDatabase();

    // Get vocabulary that has been reviewed at least once (has lastReview)
    final results = await db.rawQuery('''
      SELECT v.word
      FROM vocabulary v
      JOIN card_state cs ON v.id = cs.vocabulary_id
      WHERE v.language_code = ? AND cs.last_review IS NOT NULL
      ORDER BY cs.stability DESC
      LIMIT ?
    ''', [languageCode, limit]);

    return results.map((r) => r['word'] as String).toList();
  }

  /// Get study statistics for a language.
  Future<StudyStatistics> getStudyStatistics(String languageCode) async {
    final db = await _getDatabase();

    // Get total word count
    final totalResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM vocabulary WHERE language_code = ?',
      [languageCode],
    );
    final totalWords = totalResult.first['count'] as int? ?? 0;

    // Get due count (items where due date is in the past)
    final now = DateTime.now().toIso8601String();
    final dueResult = await db.rawQuery('''
      SELECT COUNT(*) as count FROM card_state cs
      JOIN vocabulary v ON cs.vocabulary_id = v.id
      WHERE v.language_code = ? AND cs.due <= ?
    ''', [languageCode, now]);
    final dueCount = dueResult.first['count'] as int? ?? 0;

    // Get reviewed today count
    final todayStart = DateTime.now().copyWith(
      hour: 0,
      minute: 0,
      second: 0,
      millisecond: 0,
    ).toIso8601String();
    final reviewedResult = await db.rawQuery('''
      SELECT COUNT(*) as count FROM card_state cs
      JOIN vocabulary v ON cs.vocabulary_id = v.id
      WHERE v.language_code = ? AND cs.last_review >= ?
    ''', [languageCode, todayStart]);
    final reviewedToday = reviewedResult.first['count'] as int? ?? 0;

    // Get learned count (items with at least one review)
    final learnedResult = await db.rawQuery('''
      SELECT COUNT(*) as count FROM card_state cs
      JOIN vocabulary v ON cs.vocabulary_id = v.id
      WHERE v.language_code = ? AND cs.last_review IS NOT NULL
    ''', [languageCode]);
    final learnedCount = learnedResult.first['count'] as int? ?? 0;

    return StudyStatistics(
      totalWords: totalWords,
      dueCount: dueCount,
      reviewedToday: reviewedToday,
      learnedCount: learnedCount,
    );
  }
}

/// Study statistics for a language.
class StudyStatistics {
  final int totalWords;
  final int dueCount;
  final int reviewedToday;
  final int learnedCount;

  const StudyStatistics({
    required this.totalWords,
    required this.dueCount,
    required this.reviewedToday,
    required this.learnedCount,
  });

  static const empty = StudyStatistics(
    totalWords: 0,
    dueCount: 0,
    reviewedToday: 0,
    learnedCount: 0,
  );
}

/// Information about a language pack.
class LanguageInfo {
  final String code;
  final String name;
  final String nativeName;
  final String? assetPath;

  const LanguageInfo({
    required this.code,
    required this.name,
    required this.nativeName,
    this.assetPath,
  });

  bool get isAvailable => assetPath != null;
}
