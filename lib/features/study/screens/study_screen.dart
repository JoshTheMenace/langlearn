import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fsrs/fsrs.dart';

import '../../../app/providers.dart';
import '../../../services/vocabulary_service.dart';
import '../../srs/engine.dart';
import '../../srs/models.dart';
import '../widgets/flashcard.dart';
import '../widgets/rating_buttons.dart';

/// Provider for current study session state.
final studySessionProvider =
    StateNotifierProvider.family<StudySessionNotifier, StudySessionState, String>(
  (ref, languageCode) {
    final vocabService = ref.watch(vocabularyServiceProvider);
    final srsEngine = ref.watch(srsEngineProvider);
    return StudySessionNotifier(vocabService, srsEngine, languageCode);
  },
);

/// State for a study session.
class StudySessionState {
  final List<VocabularyItem> queue;
  final int currentIndex;
  final bool isLoading;
  final bool isRevealed;
  final String? error;
  final DateTime? sessionStartTime;

  const StudySessionState({
    this.queue = const [],
    this.currentIndex = 0,
    this.isLoading = true,
    this.isRevealed = false,
    this.error,
    this.sessionStartTime,
  });

  VocabularyItem? get currentItem =>
      currentIndex < queue.length ? queue[currentIndex] : null;

  bool get isComplete => currentIndex >= queue.length && !isLoading;

  int get itemsRemaining => queue.length - currentIndex;

  int get itemsReviewed => currentIndex;

  StudySessionState copyWith({
    List<VocabularyItem>? queue,
    int? currentIndex,
    bool? isLoading,
    bool? isRevealed,
    String? error,
    DateTime? sessionStartTime,
  }) {
    return StudySessionState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isLoading: isLoading ?? this.isLoading,
      isRevealed: isRevealed ?? this.isRevealed,
      error: error,
      sessionStartTime: sessionStartTime ?? this.sessionStartTime,
    );
  }
}

/// Notifier for study session.
class StudySessionNotifier extends StateNotifier<StudySessionState> {
  final VocabularyService _vocabService;
  final SRSEngine _srsEngine;
  final String _languageCode;

  StudySessionNotifier(
    this._vocabService,
    this._srsEngine,
    this._languageCode,
  ) : super(const StudySessionState()) {
    loadStudyQueue();
  }

  Future<void> loadStudyQueue() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final allItems = await _vocabService.getVocabulary(_languageCode);
      final queue = _srsEngine.createStudyQueue(
        allItems,
        maxNewItems: 20,
        maxReviews: 100,
      );

      state = state.copyWith(
        queue: queue,
        currentIndex: 0,
        isLoading: false,
        isRevealed: false,
        sessionStartTime: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load study queue: $e',
      );
    }
  }

  void revealAnswer() {
    state = state.copyWith(isRevealed: true);
  }

  Future<void> submitRating(Rating rating) async {
    final currentItem = state.currentItem;
    if (currentItem == null) return;

    try {
      // Process the review
      final updatedItem = _srsEngine.processReview(currentItem, rating);

      // Save to database
      await _vocabService.updateCardState(updatedItem);

      // Move to next item
      state = state.copyWith(
        currentIndex: state.currentIndex + 1,
        isRevealed: false,
      );
    } catch (e) {
      state = state.copyWith(error: 'Failed to save review: $e');
    }
  }

  void reset() {
    loadStudyQueue();
  }
}

/// Main study screen.
class StudyScreen extends ConsumerStatefulWidget {
  final String languageCode;

  const StudyScreen({super.key, required this.languageCode});

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  @override
  void initState() {
    super.initState();
    // Listen for session completion to refresh statistics
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.listen<StudySessionState>(
        studySessionProvider(widget.languageCode),
        (previous, next) {
          // When session completes, refresh statistics
          if (next.isComplete && previous?.isComplete != true) {
            ref.invalidate(studyStatisticsProvider(widget.languageCode));
          }
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionState = ref.watch(studySessionProvider(widget.languageCode));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Study'),
        actions: [
          if (!sessionState.isLoading && !sessionState.isComplete)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: Text(
                  '${sessionState.itemsReviewed}/${sessionState.queue.length}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(context, sessionState),
    );
  }

  Widget _buildBody(
    BuildContext context,
    StudySessionState sessionState,
  ) {
    if (sessionState.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (sessionState.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              sessionState.error!,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                ref.read(studySessionProvider(widget.languageCode).notifier).reset();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (sessionState.queue.isEmpty) {
      return _buildEmptyState(context);
    }

    if (sessionState.isComplete) {
      return _buildCompleteState(context, sessionState);
    }

    return _buildStudyCard(context, sessionState);
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              size: 80,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text(
              'All caught up!',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'No cards due for review right now.\nCome back later or add more vocabulary.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompleteState(
    BuildContext context,
    StudySessionState sessionState,
  ) {
    final theme = Theme.of(context);
    final duration = DateTime.now()
        .difference(sessionState.sessionStartTime ?? DateTime.now());

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.celebration,
              size: 80,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text(
              'Session Complete!',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _StatRow(
              icon: Icons.check_circle,
              label: 'Cards reviewed',
              value: '${sessionState.itemsReviewed}',
            ),
            const SizedBox(height: 8),
            _StatRow(
              icon: Icons.timer,
              label: 'Time spent',
              value: '${duration.inMinutes}m ${duration.inSeconds % 60}s',
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                ref.read(studySessionProvider(widget.languageCode).notifier).reset();
              },
              child: const Text('Study More'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyCard(
    BuildContext context,
    StudySessionState sessionState,
  ) {
    final notifier = ref.read(studySessionProvider(widget.languageCode).notifier);
    final currentItem = sessionState.currentItem!;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Progress indicator
            LinearProgressIndicator(
              value: sessionState.itemsReviewed / sessionState.queue.length,
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            const SizedBox(height: 24),

            // Flashcard
            Expanded(
              child: Flashcard(
                item: currentItem,
                isRevealed: sessionState.isRevealed,
                onTap: sessionState.isRevealed ? null : notifier.revealAnswer,
              ),
            ),

            const SizedBox(height: 24),

            // Rating buttons or reveal button
            if (sessionState.isRevealed)
              RatingButtons(
                onRating: notifier.submitRating,
              )
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: notifier.revealAnswer,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Show Answer'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(label, style: theme.textTheme.bodyMedium),
        const SizedBox(width: 8),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
