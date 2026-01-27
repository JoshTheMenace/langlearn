/// Application constants.
class AppConstants {
  AppConstants._();

  /// Supported languages with their codes
  static const Map<String, String> supportedLanguages = {
    'es': 'Spanish',
    'fr': 'French',
    'de': 'German',
    'ja': 'Japanese',
    'ko': 'Korean',
    'zh': 'Chinese (Mandarin)',
    'it': 'Italian',
    'pt': 'Portuguese',
    'ru': 'Russian',
    'ar': 'Arabic',
  };

  /// Default SRS settings
  static const double defaultRetentionRate = 0.9; // 90% target retention
  static const int defaultDailyNewCards = 20;
  static const int defaultDailyReviews = 100;

  /// Session settings
  static const int defaultSessionDurationMinutes = 15;
  static const int maxSessionDurationMinutes = 60;
  static const int minSessionDurationMinutes = 5;

  /// Database
  static const String databaseName = 'langlearn.db';
  static const int databaseVersion = 1;

  /// Hive boxes
  static const String settingsBox = 'settings';
  static const String cacheBox = 'cache';

  /// UI constants
  static const double defaultPadding = 16.0;
  static const double largePadding = 24.0;
  static const double cardBorderRadius = 12.0;
  static const double flashcardBorderRadius = 20.0;

  /// Animation durations (milliseconds)
  static const int flashcardAnimationDuration = 300;
  static const int defaultAnimationDuration = 200;

  /// API timeouts (seconds)
  static const int apiConnectTimeout = 30;
  static const int apiReceiveTimeout = 60;

  /// Study session limits
  static const int maxKnownVocabForAI = 50;
  static const int defaultSentenceCount = 3;
}
