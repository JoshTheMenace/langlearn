import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/context/service.dart';
import '../features/learner/repository.dart';
import '../features/srs/engine.dart';
import '../services/gemini_service.dart';
import '../services/opik_service.dart';
import '../services/vocabulary_service.dart';

/// Opik service provider
final opikServiceProvider = Provider<OpikService>((ref) {
  return OpikService();
});

/// Gemini service provider
final geminiServiceProvider = Provider<GeminiService>((ref) {
  final opik = ref.watch(opikServiceProvider);
  return GeminiService(opikService: opik);
});

/// SRS engine provider
final srsEngineProvider = Provider<SRSEngine>((ref) {
  return SRSEngine();
});

/// Vocabulary service provider
final vocabularyServiceProvider = Provider<VocabularyService>((ref) {
  return VocabularyService();
});

/// Learner repository provider
final learnerRepositoryProvider = Provider<LearnerRepository>((ref) {
  return LearnerRepository();
});

/// Context service provider
final contextServiceProvider = Provider<ContextService>((ref) {
  return ContextService();
});

/// Current user ID provider (simplified - would be from auth in real app)
final currentUserIdProvider = Provider<String>((ref) {
  return 'default-user';
});

/// Current language code provider
final currentLanguageProvider = StateProvider<String?>((ref) {
  return null;
});

/// Study statistics provider - auto-refreshes when language changes
final studyStatisticsProvider = FutureProvider.family<StudyStatistics, String>((ref, languageCode) async {
  final vocabService = ref.watch(vocabularyServiceProvider);
  return vocabService.getStudyStatistics(languageCode);
});
