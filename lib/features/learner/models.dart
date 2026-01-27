import 'package:equatable/equatable.dart';

/// A learner's profile containing their preferences and settings.
class LearnerProfile extends Equatable {
  final String id;
  final String nativeLanguage;
  final List<LanguageProgress> languages;
  final List<String> interests;
  final int dailyGoalMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LearnerProfile({
    required this.id,
    required this.nativeLanguage,
    this.languages = const [],
    this.interests = const [],
    this.dailyGoalMinutes = 15,
    required this.createdAt,
    required this.updatedAt,
  });

  factory LearnerProfile.create({
    required String id,
    required String nativeLanguage,
    List<String> interests = const [],
    int dailyGoalMinutes = 15,
  }) {
    final now = DateTime.now();
    return LearnerProfile(
      id: id,
      nativeLanguage: nativeLanguage,
      languages: [],
      interests: interests,
      dailyGoalMinutes: dailyGoalMinutes,
      createdAt: now,
      updatedAt: now,
    );
  }

  LearnerProfile copyWith({
    String? nativeLanguage,
    List<LanguageProgress>? languages,
    List<String>? interests,
    int? dailyGoalMinutes,
  }) {
    return LearnerProfile(
      id: id,
      nativeLanguage: nativeLanguage ?? this.nativeLanguage,
      languages: languages ?? this.languages,
      interests: interests ?? this.interests,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'native_language': nativeLanguage,
      'interests': interests.join(','),
      'daily_goal_minutes': dailyGoalMinutes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory LearnerProfile.fromMap(
    Map<String, dynamic> map, {
    List<LanguageProgress> languages = const [],
  }) {
    final interestsStr = map['interests'] as String?;
    return LearnerProfile(
      id: map['id'] as String,
      nativeLanguage: map['native_language'] as String,
      languages: languages,
      interests: interestsStr != null && interestsStr.isNotEmpty
          ? interestsStr.split(',')
          : [],
      dailyGoalMinutes: map['daily_goal_minutes'] as int? ?? 15,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  @override
  List<Object?> get props =>
      [id, nativeLanguage, languages, interests, dailyGoalMinutes];
}

/// Progress for a specific language being learned.
class LanguageProgress extends Equatable {
  final String id;
  final String learnerId;
  final String languageCode;
  final String languageName;
  final String level;
  final int totalItemsLearned;
  final int currentStreak;
  final Duration totalStudyTime;
  final DateTime? lastStudyDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LanguageProgress({
    required this.id,
    required this.learnerId,
    required this.languageCode,
    required this.languageName,
    this.level = 'beginner',
    this.totalItemsLearned = 0,
    this.currentStreak = 0,
    this.totalStudyTime = Duration.zero,
    this.lastStudyDate,
    required this.createdAt,
    required this.updatedAt,
  });

  factory LanguageProgress.create({
    required String id,
    required String learnerId,
    required String languageCode,
    required String languageName,
    String level = 'beginner',
  }) {
    final now = DateTime.now();
    return LanguageProgress(
      id: id,
      learnerId: learnerId,
      languageCode: languageCode,
      languageName: languageName,
      level: level,
      createdAt: now,
      updatedAt: now,
    );
  }

  LanguageProgress copyWith({
    String? level,
    int? totalItemsLearned,
    int? currentStreak,
    Duration? totalStudyTime,
    DateTime? lastStudyDate,
  }) {
    return LanguageProgress(
      id: id,
      learnerId: learnerId,
      languageCode: languageCode,
      languageName: languageName,
      level: level ?? this.level,
      totalItemsLearned: totalItemsLearned ?? this.totalItemsLearned,
      currentStreak: currentStreak ?? this.currentStreak,
      totalStudyTime: totalStudyTime ?? this.totalStudyTime,
      lastStudyDate: lastStudyDate ?? this.lastStudyDate,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'learner_id': learnerId,
      'language_code': languageCode,
      'language_name': languageName,
      'level': level,
      'total_items_learned': totalItemsLearned,
      'current_streak': currentStreak,
      'total_study_time_seconds': totalStudyTime.inSeconds,
      'last_study_date': lastStudyDate?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory LanguageProgress.fromMap(Map<String, dynamic> map) {
    return LanguageProgress(
      id: map['id'] as String,
      learnerId: map['learner_id'] as String,
      languageCode: map['language_code'] as String,
      languageName: map['language_name'] as String,
      level: map['level'] as String? ?? 'beginner',
      totalItemsLearned: map['total_items_learned'] as int? ?? 0,
      currentStreak: map['current_streak'] as int? ?? 0,
      totalStudyTime:
          Duration(seconds: map['total_study_time_seconds'] as int? ?? 0),
      lastStudyDate: map['last_study_date'] != null
          ? DateTime.parse(map['last_study_date'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  @override
  List<Object?> get props => [
        id,
        languageCode,
        level,
        totalItemsLearned,
        currentStreak,
        totalStudyTime,
      ];
}

/// A study session record.
class StudySession extends Equatable {
  final String id;
  final String learnerId;
  final String languageCode;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int itemsReviewed;
  final int correctCount;

  const StudySession({
    required this.id,
    required this.learnerId,
    required this.languageCode,
    required this.startedAt,
    this.endedAt,
    this.itemsReviewed = 0,
    this.correctCount = 0,
  });

  factory StudySession.start({
    required String id,
    required String learnerId,
    required String languageCode,
  }) {
    return StudySession(
      id: id,
      learnerId: learnerId,
      languageCode: languageCode,
      startedAt: DateTime.now(),
    );
  }

  StudySession copyWith({
    DateTime? endedAt,
    int? itemsReviewed,
    int? correctCount,
  }) {
    return StudySession(
      id: id,
      learnerId: learnerId,
      languageCode: languageCode,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      itemsReviewed: itemsReviewed ?? this.itemsReviewed,
      correctCount: correctCount ?? this.correctCount,
    );
  }

  /// End the session and calculate final stats.
  StudySession end() {
    return copyWith(endedAt: DateTime.now());
  }

  /// Add a review result to this session.
  StudySession addReview({required bool correct}) {
    return copyWith(
      itemsReviewed: itemsReviewed + 1,
      correctCount: correct ? correctCount + 1 : correctCount,
    );
  }

  /// Duration of the session (or elapsed time if not ended).
  Duration get duration {
    final end = endedAt ?? DateTime.now();
    return end.difference(startedAt);
  }

  /// Accuracy as a percentage (0-100).
  double get accuracy {
    if (itemsReviewed == 0) return 0;
    return (correctCount / itemsReviewed) * 100;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'learner_id': learnerId,
      'language_code': languageCode,
      'started_at': startedAt.toIso8601String(),
      'ended_at': endedAt?.toIso8601String(),
      'items_reviewed': itemsReviewed,
      'correct_count': correctCount,
    };
  }

  factory StudySession.fromMap(Map<String, dynamic> map) {
    return StudySession(
      id: map['id'] as String,
      learnerId: map['learner_id'] as String,
      languageCode: map['language_code'] as String,
      startedAt: DateTime.parse(map['started_at'] as String),
      endedAt: map['ended_at'] != null
          ? DateTime.parse(map['ended_at'] as String)
          : null,
      itemsReviewed: map['items_reviewed'] as int? ?? 0,
      correctCount: map['correct_count'] as int? ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      [id, learnerId, languageCode, startedAt, itemsReviewed, correctCount];
}
