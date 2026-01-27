import 'package:fsrs/fsrs.dart';

import '../../core/constants.dart';
import 'models.dart';

/// Adaptive SRS Engine using the FSRS algorithm.
///
/// This engine wraps the FSRS package to provide spaced repetition
/// scheduling for vocabulary items.
class SRSEngine {
  final FSRS _fsrs;

  /// Create an SRS engine with custom or default parameters.
  SRSEngine({Parameters? parameters})
      : _fsrs = FSRS(parameters ?? _defaultParameters());

  /// Default FSRS parameters optimized for language learning.
  static Parameters _defaultParameters() {
    return Parameters()
      ..requestRetention = AppConstants.defaultRetentionRate
      ..maximumInterval = 36500 // 100 years max
      ..w = [
        0.4072,
        1.1829,
        3.1262,
        15.4722,
        7.2102,
        0.5316,
        1.0651,
        0.0234,
        1.616,
        0.1544,
        1.0824,
        1.9813,
        0.0953,
        0.2975,
        2.2042,
        0.2407,
        2.9466,
        0.5034,
        0.6567
      ]; // FSRS-5 optimal weights
  }

  /// Schedule the next review for a card based on the rating.
  ///
  /// Returns the updated card with new scheduling information.
  Card scheduleReview(Card card, Rating rating, {DateTime? now}) {
    final reviewTime = now ?? DateTime.now();
    final scheduling = _fsrs.repeat(card, reviewTime);
    return scheduling[rating]!.card;
  }

  /// Get all possible scheduling outcomes for a card.
  ///
  /// Returns a map of Rating -> SchedulingInfo for UI preview.
  Map<Rating, SchedulingInfo> previewScheduling(Card card, {DateTime? now}) {
    final reviewTime = now ?? DateTime.now();
    return _fsrs.repeat(card, reviewTime);
  }

  /// Get items that are due for review.
  ///
  /// Returns items sorted by how overdue they are (most overdue first).
  List<VocabularyItem> getDueItems(List<VocabularyItem> items,
      {DateTime? now}) {
    final currentTime = now ?? DateTime.now();
    return items
        .where((item) => item.fsrsCard.due.isBefore(currentTime))
        .toList()
      ..sort((a, b) => a.fsrsCard.due.compareTo(b.fsrsCard.due));
  }

  /// Get new items that haven't been studied yet.
  List<VocabularyItem> getNewItems(List<VocabularyItem> items) {
    return items.where((item) => item.isNew).toList();
  }

  /// Get items in the learning phase.
  List<VocabularyItem> getLearningItems(List<VocabularyItem> items) {
    return items
        .where((item) =>
            item.fsrsCard.state == State.learning ||
            item.fsrsCard.state == State.relearning)
        .toList();
  }

  /// Get items in the review phase.
  List<VocabularyItem> getReviewItems(List<VocabularyItem> items) {
    return items
        .where((item) => item.fsrsCard.state == State.review)
        .toList();
  }

  /// Calculate the retrievability (probability of recall) for a card.
  double getRetrievability(Card card, {DateTime? now}) {
    final currentTime = now ?? DateTime.now();
    return _fsrs.getRetrievability(card, currentTime) ?? 1.0;
  }

  /// Calculate statistics for a list of items.
  SRSStats calculateStats(
    List<VocabularyItem> items,
    List<ReviewResult> todayReviews, {
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();

    final newItems = getNewItems(items);
    final learningItems = getLearningItems(items);
    final reviewItems = getReviewItems(items);
    final dueItems = getDueItems(items, now: currentTime);

    // Calculate average retention
    double totalRetention = 0;
    int retentionCount = 0;
    for (final item in items) {
      if (!item.isNew) {
        totalRetention += getRetrievability(item.fsrsCard, now: currentTime);
        retentionCount++;
      }
    }
    final avgRetention =
        retentionCount > 0 ? totalRetention / retentionCount : 0.0;

    return SRSStats(
      totalItems: items.length,
      newItems: newItems.length,
      learningItems: learningItems.length,
      reviewItems: reviewItems.length,
      dueItems: dueItems.length,
      averageRetention: avgRetention,
      reviewsToday: todayReviews.length,
    );
  }

  /// Create a study queue with new and due items.
  ///
  /// Prioritizes due items, then adds new items up to the daily limit.
  List<VocabularyItem> createStudyQueue(
    List<VocabularyItem> items, {
    int maxNewItems = AppConstants.defaultDailyNewCards,
    int maxReviews = AppConstants.defaultDailyReviews,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final queue = <VocabularyItem>[];

    // Add due items first (up to maxReviews)
    final due = getDueItems(items, now: currentTime);
    queue.addAll(due.take(maxReviews));

    // Add new items if we have room
    final remainingSlots = maxReviews - queue.length;
    if (remainingSlots > 0) {
      final newItems = getNewItems(items);
      queue.addAll(newItems.take(remainingSlots.clamp(0, maxNewItems)));
    }

    return queue;
  }

  /// Process a review and return the updated item.
  VocabularyItem processReview(
    VocabularyItem item,
    Rating rating, {
    DateTime? now,
  }) {
    final newCard = scheduleReview(item.fsrsCard, rating, now: now);
    return item.copyWithCard(newCard);
  }
}
