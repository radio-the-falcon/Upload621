import 'package:flutter/material.dart';

/// Displays tag count progress toward the minimum 10 tags and colour-coded
/// tiers encouraging more tags.
class TagProgressBar extends StatelessWidget {
  const TagProgressBar({
    super.key,
    required this.tagCount,
    required this.minimumRequired,
    this.detailsTagCount = 0,
  });

  static const int _amberThreshold = 15;
  static const int _greenThreshold = 25;

  final int tagCount;
  final int minimumRequired;
  final int detailsTagCount;

  Color _barColor() {
    if (tagCount < _amberThreshold) return Colors.redAccent;
    if (tagCount < _greenThreshold) return Colors.amber;
    return Colors.green;
  }

  String _emoji() {
    if (tagCount < minimumRequired) return '😞';
    if (tagCount < _amberThreshold) return '😐';
    if (tagCount < _greenThreshold) return '🙂';
    return '😁';
  }

  String _statusText() {
    if (tagCount < minimumRequired) {
      final remaining = minimumRequired - tagCount;
      return '${_emoji()} Need $remaining more '
          '${remaining == 1 ? 'tag' : 'tags'} (minimum $minimumRequired)';
    }
    if (tagCount < _amberThreshold) {
      return '${_emoji()} Minimum met — more tags is better!';
    }
    if (tagCount < _greenThreshold) {
      return '${_emoji()} More tags is better!';
    }
    return '${_emoji()} Great! More tags is always better.';
  }

  @override
  Widget build(BuildContext context) {
    final color = _barColor();
    final progress = (tagCount / minimumRequired).clamp(0.0, 1.0);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$tagCount / $minimumRequired min tags',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                ),
                if (detailsTagCount > 0)
                  Text(
                    'Includes $detailsTagCount from Details',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: Colors.white.withValues(alpha: 0.1),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _statusText(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.78),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
