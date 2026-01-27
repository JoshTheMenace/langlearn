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

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withOpacity(0.1),
        foregroundColor: color,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withOpacity(0.3)),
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
    );
  }
}
