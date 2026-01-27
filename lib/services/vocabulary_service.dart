import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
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
  Future<List<VocabularyItem>> getVocabulary(String languageCode) async {
    final db = await _getDatabase();

    final vocabResults = await db.query(
      'vocabulary',
      where: 'language_code = ?',
      whereArgs: [languageCode],
    );

    final items = <VocabularyItem>[];
    for (final vocab in vocabResults) {
      final cardResults = await db.query(
        'card_state',
        where: 'vocabulary_id = ?',
        whereArgs: [vocab['id']],
      );

      items.add(VocabularyItem.fromMap(
        vocab,
        cardResults.isNotEmpty ? cardResults.first : null,
      ));
    }

    return items;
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

    await db.update(
      'card_state',
      item.cardToMap(),
      where: 'vocabulary_id = ?',
      whereArgs: [item.id],
    );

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
  Future<void> deleteLanguageVocabulary(String languageCode) async {
    final db = await _getDatabase();

    // Get all vocabulary IDs for this language
    final vocabIds = await db.query(
      'vocabulary',
      columns: ['id'],
      where: 'language_code = ?',
      whereArgs: [languageCode],
    );

    // Delete card states
    for (final vocab in vocabIds) {
      await db.delete(
        'card_state',
        where: 'vocabulary_id = ?',
        whereArgs: [vocab['id']],
      );
    }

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

    // Get vocabulary that has been reviewed at least once
    final results = await db.rawQuery('''
      SELECT v.word
      FROM vocabulary v
      JOIN card_state cs ON v.id = cs.vocabulary_id
      WHERE v.language_code = ? AND cs.reps > 0
      ORDER BY cs.stability DESC
      LIMIT ?
    ''', [languageCode, limit]);

    return results.map((r) => r['word'] as String).toList();
  }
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
