import 'package:flutter/material.dart';

import '../../../core/constants.dart';
import '../../srs/models.dart';

/// Flashcard widget for vocabulary review.
class Flashcard extends StatelessWidget {
  final VocabularyItem item;
  final bool isRevealed;
  final VoidCallback? onTap;

  const Flashcard({
    super.key,
    required this.item,
    required this.isRevealed,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label: isRevealed
          ? 'Flashcard showing ${item.word} means ${item.meaning}'
          : 'Flashcard showing ${item.word}, tap to reveal meaning',
      hint: isRevealed ? null : 'Double tap to reveal the answer',
      button: !isRevealed,
      child: GestureDetector(
        onTap: onTap,
        child: Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.flashcardBorderRadius),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: AppConstants.flashcardAnimationDuration),
            transitionBuilder: (child, animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: isRevealed
                ? _buildRevealedCard(context, theme)
                : _buildQuestionCard(context, theme),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestionCard(BuildContext context, ThemeData theme) {
    return Container(
      key: const ValueKey('question'),
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // State indicator
          _buildStateChip(context, theme),
          const SizedBox(height: 24),

          // Word
          Text(
            item.word,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),

          // Reading/pronunciation
          if (item.reading != null) ...[
            const SizedBox(height: 8),
            Text(
              item.reading!,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],

          const SizedBox(height: 32),

          // Hint
          Text(
            'Tap to reveal',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevealedCard(BuildContext context, ThemeData theme) {
    return Container(
      key: const ValueKey('answer'),
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Word
          Text(
            item.word,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),

          // Reading
          if (item.reading != null) ...[
            const SizedBox(height: 4),
            Text(
              item.reading!,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],

          const Divider(height: 32),

          // Meaning
          Text(
            item.meaning,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),

          // Example sentence
          if (item.exampleSentence != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'Example',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.exampleSentence!,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStateChip(BuildContext context, ThemeData theme) {
    String label;
    Color color;

    if (item.isNew) {
      label = 'New';
      color = Colors.blue;
    } else if (item.fsrsCard.state.index <= 1) {
      label = 'Learning';
      color = Colors.orange;
    } else {
      label = 'Review';
      color = Colors.green;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
