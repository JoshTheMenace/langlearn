import 'dart:math';

import '../learner/models.dart';

/// Study recommendation based on user's patterns.
class StudyRecommendation {
  final String optimalTime;
  final int recommendedDurationMinutes;
  final int itemsDue;
  final int streakDays;
  final String motivationalMessage;

  const StudyRecommendation({
    required this.optimalTime,
    required this.recommendedDurationMinutes,
    required this.itemsDue,
    required this.streakDays,
    required this.motivationalMessage,
  });
}

/// Service for context-aware study recommendations.
///
/// Analyzes user patterns to provide optimal study suggestions.
class ContextService {
  /// Get a study recommendation for the learner.
  StudyRecommendation getRecommendation(
    LearnerProfile profile,
    List<StudySession> history, {
    int? currentStreak,
    int? itemsDue,
  }) {
    final optimalTime = _detectBestStudyTime(history);
    final recommendedDuration = _calculateRecommendedDuration(
      history,
      profile.dailyGoalMinutes,
    );
    final streak = currentStreak ?? _calculateStreakFromHistory(history);
    final message = _getMotivationalMessage(streak, itemsDue ?? 0);

    return StudyRecommendation(
      optimalTime: optimalTime,
      recommendedDurationMinutes: recommendedDuration,
      itemsDue: itemsDue ?? 0,
      streakDays: streak,
      motivationalMessage: message,
    );
  }

  /// Detect the best time of day for studying based on performance.
  String _detectBestStudyTime(List<StudySession> history) {
    if (history.isEmpty) return 'anytime';

    final morningAccuracy = <double>[];
    final afternoonAccuracy = <double>[];
    final eveningAccuracy = <double>[];

    for (final session in history) {
      if (session.itemsReviewed == 0) continue;

      final hour = session.startedAt.hour;
      final accuracy = session.accuracy;

      if (hour >= 5 && hour < 12) {
        morningAccuracy.add(accuracy);
      } else if (hour >= 12 && hour < 17) {
        afternoonAccuracy.add(accuracy);
      } else {
        eveningAccuracy.add(accuracy);
      }
    }

    double avgMorning = _average(morningAccuracy);
    double avgAfternoon = _average(afternoonAccuracy);
    double avgEvening = _average(eveningAccuracy);

    // If not enough data for a time slot, treat as neutral
    if (morningAccuracy.length < 3) avgMorning = -1;
    if (afternoonAccuracy.length < 3) avgAfternoon = -1;
    if (eveningAccuracy.length < 3) avgEvening = -1;

    if (avgMorning >= avgAfternoon && avgMorning >= avgEvening && avgMorning > 0) {
      return 'morning';
    } else if (avgAfternoon >= avgEvening && avgAfternoon > 0) {
      return 'afternoon';
    } else if (avgEvening > 0) {
      return 'evening';
    }

    return 'anytime';
  }

  /// Calculate recommended session duration based on history.
  int _calculateRecommendedDuration(
    List<StudySession> history,
    int dailyGoal,
  ) {
    if (history.isEmpty) return dailyGoal;

    // Calculate average session duration
    final durations = history
        .where((s) => s.endedAt != null)
        .map((s) => s.duration.inMinutes)
        .where((d) => d > 0 && d < 120) // Filter unrealistic values
        .toList();

    if (durations.isEmpty) return dailyGoal;

    final avgDuration = _average(durations.map((d) => d.toDouble()).toList());

    // Recommend slightly more than average, capped at 30 minutes
    final recommended = (avgDuration + 5).round();
    return min(max(recommended, 5), 30);
  }

  /// Calculate streak from session history.
  int _calculateStreakFromHistory(List<StudySession> history) {
    if (history.isEmpty) return 0;

    // Sort by date descending
    final sorted = List<StudySession>.from(history)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    // Get unique study dates
    final studyDates = <DateTime>{};
    for (final session in sorted) {
      final date = DateTime(
        session.startedAt.year,
        session.startedAt.month,
        session.startedAt.day,
      );
      studyDates.add(date);
    }

    final sortedDates = studyDates.toList()..sort((a, b) => b.compareTo(a));

    int streak = 0;
    DateTime expectedDate = DateTime.now();
    expectedDate = DateTime(expectedDate.year, expectedDate.month, expectedDate.day);

    for (final date in sortedDates) {
      final diff = expectedDate.difference(date).inDays;

      if (diff == 0 || diff == 1) {
        streak++;
        expectedDate = date.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    return streak;
  }

  /// Get a motivational message based on streak and due items.
  String _getMotivationalMessage(int streak, int itemsDue) {
    if (streak == 0) {
      return 'Start your learning journey today!';
    } else if (streak == 1) {
      return 'Great start! Keep it up tomorrow.';
    } else if (streak < 7) {
      return '$streak days strong! Building a habit.';
    } else if (streak < 30) {
      return 'Amazing! $streak day streak! You\'re on fire!';
    } else if (streak < 100) {
      return 'Incredible $streak day streak! You\'re unstoppable!';
    } else {
      return 'Legendary! $streak days of dedication!';
    }
  }

  /// Calculate average of a list of doubles.
  double _average(List<double> values) {
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  /// Get optimal new cards per day based on performance.
  int getOptimalNewCardsPerDay(
    List<StudySession> recentSessions, {
    int defaultCards = 20,
    int minCards = 5,
    int maxCards = 50,
  }) {
    if (recentSessions.isEmpty) return defaultCards;

    // Calculate recent accuracy
    int totalItems = 0;
    int totalCorrect = 0;

    for (final session in recentSessions) {
      totalItems += session.itemsReviewed;
      totalCorrect += session.correctCount;
    }

    if (totalItems == 0) return defaultCards;

    final accuracy = totalCorrect / totalItems;

    // Adjust based on performance
    if (accuracy >= 0.9) {
      // High performance - can handle more
      return min(defaultCards + 5, maxCards);
    } else if (accuracy >= 0.8) {
      // Good performance - maintain
      return defaultCards;
    } else if (accuracy >= 0.7) {
      // Struggling a bit - reduce slightly
      return max(defaultCards - 5, minCards);
    } else {
      // Low performance - focus on review
      return minCards;
    }
  }

  /// Check if user should take a break.
  bool shouldTakeBreak(
    StudySession currentSession, {
    int maxMinutes = 30,
    int maxItems = 100,
  }) {
    if (currentSession.duration.inMinutes >= maxMinutes) {
      return true;
    }
    if (currentSession.itemsReviewed >= maxItems) {
      return true;
    }
    return false;
  }

  /// Get session summary for end of session.
  Map<String, dynamic> getSessionSummary(StudySession session) {
    return {
      'duration': session.duration,
      'itemsReviewed': session.itemsReviewed,
      'correctCount': session.correctCount,
      'accuracy': session.accuracy,
      'rating': _getSessionRating(session),
    };
  }

  /// Rate the session performance.
  String _getSessionRating(StudySession session) {
    if (session.itemsReviewed < 5) return 'incomplete';

    final accuracy = session.accuracy;
    if (accuracy >= 90) return 'excellent';
    if (accuracy >= 80) return 'good';
    if (accuracy >= 70) return 'fair';
    return 'needs_practice';
  }
}
