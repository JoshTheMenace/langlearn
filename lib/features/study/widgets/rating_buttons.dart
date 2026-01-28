import 'package:flutter/material.dart';
import 'package:fsrs/fsrs.dart';

/// Rating buttons for SRS review.
class RatingButtons extends StatelessWidget {
  final void Function(Rating) onRating;

  const RatingButtons({
    super.key,
    required this.onRating,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _RatingButton(
            rating: Rating.again,
            label: 'Again',
            color: Colors.red,
            onPressed: () => onRating(Rating.again),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _RatingButton(
            rating: Rating.hard,
            label: 'Hard',
            color: Colors.orange,
            onPressed: () => onRating(Rating.hard),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _RatingButton(
            rating: Rating.good,
            label: 'Good',
            color: Colors.green,
            onPressed: () => onRating(Rating.good),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _RatingButton(
            rating: Rating.easy,
            label: 'Easy',
            color: Colors.blue,
            onPressed: () => onRating(Rating.easy),
          ),
        ),
      ],
    );
  }
}

class _RatingButton extends StatelessWidget {
  final Rating rating;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const _RatingButton({
    required this.rating,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  String get _accessibilityHint {
    switch (rating) {
      case Rating.again:
        return 'Select if you did not remember the answer';
      case Rating.hard:
        return 'Select if you remembered with difficulty';
      case Rating.good:
        return 'Select if you remembered correctly';
      case Rating.easy:
        return 'Select if the answer was very easy';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label rating',
      hint: _accessibilityHint,
      button: true,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color.withValues(alpha: 0.1),
          foregroundColor: color,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: color.withValues(alpha: 0.3)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
