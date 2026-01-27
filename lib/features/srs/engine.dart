import 'package:fsrs/fsrs.dart';

import '../../core/constants.dart';
import 'models.dart';

/// Scheduling preview info for a single rating option.
class SchedulingPreview {
  final Card card;
  final DateTime due;

  const SchedulingPreview({required this.card, required this.due});
}

/// Adaptive SRS Engine using the FSRS algorithm.
///
/// This engine wraps the FSRS package to provide spaced repetition
/// scheduling for vocabulary items.
class SRSEngine {
  final Scheduler _scheduler;

  /// Create an SRS engine with custom or default parameters.
  SRSEngine({Scheduler? scheduler})
      : _scheduler = scheduler ?? _defaultScheduler();

  /// Default FSRS scheduler optimized for language learning.
  static Scheduler _defaultScheduler() {
    return Scheduler(
      desiredRetention: AppConstants.defaultRetentionRate,
      maximumInterval: 36500, // 100 years max
      enableFuzzing: false, // Disable fuzzing for predictable tests
    );
  }

  /// Schedule the next review for a card based on the rating.
  ///
  /// Returns the updated card with new scheduling information.
  Card scheduleReview(Card card, Rating rating, {DateTime? now}) {
    final reviewTime = (now ?? DateTime.now()).toUtc();
    final result = _scheduler.reviewCard(card, rating, reviewDateTime: reviewTime);
    return result.card;
  }

  /// Get all possible scheduling outcomes for a card.
  ///
  /// Returns a map of Rating -> SchedulingPreview for UI preview.
  Map<Rating, SchedulingPreview> previewScheduling(Card card, {DateTime? now}) {
    final reviewTime = (now ?? DateTime.now()).toUtc();
    final results = <Rating, SchedulingPreview>{};

    for (final rating in Rating.values) {
      final result = _scheduler.reviewCard(
        card.copyWith(), // Use a copy to avoid mutation
        rating,
        reviewDateTime: reviewTime,
      );
      results[rating] = SchedulingPreview(card: result.card, due: result.card.due);
    }

    return results;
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
    final currentTime = (now ?? DateTime.now()).toUtc();
    // New cards (no lastReview) have full retrievability
    if (card.lastReview == null) {
      return 1.0;
    }
    return _scheduler.getCardRetrievability(card, currentDateTime: currentTime);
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
