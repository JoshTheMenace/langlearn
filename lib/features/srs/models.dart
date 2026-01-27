import 'package:equatable/equatable.dart';
import 'package:fsrs/fsrs.dart';

/// A vocabulary item that can be studied.
class VocabularyItem extends Equatable {
  final String id;
  final String word;
  final String? reading;
  final String meaning;
  final String? exampleSentence;
  final String languageCode;
  final String level;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// FSRS card state for scheduling
  final Card fsrsCard;

  const VocabularyItem({
    required this.id,
    required this.word,
    this.reading,
    required this.meaning,
    this.exampleSentence,
    required this.languageCode,
    this.level = 'beginner',
    required this.createdAt,
    required this.updatedAt,
    required this.fsrsCard,
  });

  /// Create a new vocabulary item with default FSRS card
  factory VocabularyItem.create({
    required String id,
    required String word,
    String? reading,
    required String meaning,
    String? exampleSentence,
    required String languageCode,
    String level = 'beginner',
  }) {
    final now = DateTime.now();
    return VocabularyItem(
      id: id,
      word: word,
      reading: reading,
      meaning: meaning,
      exampleSentence: exampleSentence,
      languageCode: languageCode,
      level: level,
      createdAt: now,
      updatedAt: now,
      fsrsCard: Card(cardId: now.millisecondsSinceEpoch),
    );
  }

  /// Copy with updated FSRS card
  VocabularyItem copyWithCard(Card card) {
    return VocabularyItem(
      id: id,
      word: word,
      reading: reading,
      meaning: meaning,
      exampleSentence: exampleSentence,
      languageCode: languageCode,
      level: level,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      fsrsCard: card,
    );
  }

  /// Check if this item is due for review
  bool get isDue => fsrsCard.due.isBefore(DateTime.now());

  /// Check if this is a new item (never reviewed)
  /// In FSRS v2, new cards are in learning state with step 0 and no lastReview
  bool get isNew => fsrsCard.lastReview == null;

  /// Convert to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'word': word,
      'reading': reading,
      'meaning': meaning,
      'example_sentence': exampleSentence,
      'language_code': languageCode,
      'level': level,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Convert FSRS card to database map for INSERT (includes vocabulary_id)
  Map<String, dynamic> cardToMap() {
    return {
      'vocabulary_id': id,
      'card_id': fsrsCard.cardId,
      'due': fsrsCard.due.toIso8601String(),
      'stability': fsrsCard.stability ?? 0.0,
      'difficulty': fsrsCard.difficulty ?? 0.0,
      'step': fsrsCard.step,
      'state': fsrsCard.state.value,
      'last_review': fsrsCard.lastReview?.toIso8601String(),
    };
  }

  /// Convert FSRS card to database map for UPDATE (excludes vocabulary_id key)
  Map<String, dynamic> cardToUpdateMap() {
    return {
      'card_id': fsrsCard.cardId,
      'due': fsrsCard.due.toIso8601String(),
      'stability': fsrsCard.stability ?? 0.0,
      'difficulty': fsrsCard.difficulty ?? 0.0,
      'step': fsrsCard.step,
      'state': fsrsCard.state.value,
      'last_review': fsrsCard.lastReview?.toIso8601String(),
    };
  }

  /// Create from database map
  factory VocabularyItem.fromMap(
      Map<String, dynamic> map, Map<String, dynamic>? cardMap) {
    Card card;
    if (cardMap != null) {
      final stateValue = cardMap['state'] as int;
      card = Card(
        cardId: cardMap['card_id'] as int? ?? DateTime.now().millisecondsSinceEpoch,
        due: DateTime.parse(cardMap['due'] as String),
        stability: cardMap['stability'] != null ? (cardMap['stability'] as num).toDouble() : null,
        difficulty: cardMap['difficulty'] != null ? (cardMap['difficulty'] as num).toDouble() : null,
        step: cardMap['step'] as int?,
        state: State.fromValue(stateValue),
        lastReview: cardMap['last_review'] != null
            ? DateTime.parse(cardMap['last_review'] as String)
            : null,
      );
    } else {
      card = Card(cardId: DateTime.now().millisecondsSinceEpoch);
    }

    return VocabularyItem(
      id: map['id'] as String,
      word: map['word'] as String,
      reading: map['reading'] as String?,
      meaning: map['meaning'] as String,
      exampleSentence: map['example_sentence'] as String?,
      languageCode: map['language_code'] as String,
      level: map['level'] as String? ?? 'beginner',
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      fsrsCard: card,
    );
  }

  @override
  List<Object?> get props => [id, word, meaning, languageCode];
}

/// Result of a review session.
class ReviewResult extends Equatable {
  final String id;
  final String vocabularyId;
  final Rating rating;
  final int responseTimeMs;
  final DateTime reviewedAt;

  const ReviewResult({
    required this.id,
    required this.vocabularyId,
    required this.rating,
    required this.responseTimeMs,
    required this.reviewedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'vocabulary_id': vocabularyId,
      'rating': rating.index,
      'response_time_ms': responseTimeMs,
      'reviewed_at': reviewedAt.toIso8601String(),
    };
  }

  factory ReviewResult.fromMap(Map<String, dynamic> map) {
    return ReviewResult(
      id: map['id'] as String,
      vocabularyId: map['vocabulary_id'] as String,
      rating: Rating.values[map['rating'] as int],
      responseTimeMs: map['response_time_ms'] as int,
      reviewedAt: DateTime.parse(map['reviewed_at'] as String),
    );
  }

  @override
  List<Object?> get props => [id, vocabularyId, rating, responseTimeMs];
}

/// Statistics for SRS performance.
class SRSStats extends Equatable {
  final int totalItems;
  final int newItems;
  final int learningItems;
  final int reviewItems;
  final int dueItems;
  final double averageRetention;
  final int reviewsToday;

  const SRSStats({
    required this.totalItems,
    required this.newItems,
    required this.learningItems,
    required this.reviewItems,
    required this.dueItems,
    required this.averageRetention,
    required this.reviewsToday,
  });

  factory SRSStats.empty() {
    return const SRSStats(
      totalItems: 0,
      newItems: 0,
      learningItems: 0,
      reviewItems: 0,
      dueItems: 0,
      averageRetention: 0.0,
      reviewsToday: 0,
    );
  }

  @override
  List<Object?> get props => [
        totalItems,
        newItems,
        learningItems,
        reviewItems,
        dueItems,
        averageRetention,
        reviewsToday,
      ];
}
