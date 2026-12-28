import 'package:flutter/material.dart';

/// Displays the current step in the 3-screen upload flow.
class StepProgressHeader extends StatelessWidget {
  const StepProgressHeader({
    super.key,
    required this.currentStep,
    this.labels = const ['Media', 'Post Info', 'Characters', 'Tags', 'Upload'],
  });

  /// Zero-based index of the active step.
  final int currentStep;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            _StepBadge(
              index: i,
              label: labels[i],
              isActive: i == currentStep,
              isCompleted: i < currentStep,
              colorScheme: colorScheme,
            ),
            if (i < labels.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: i < currentStep
                      ? colorScheme.primary
                      : Colors.white.withValues(alpha: 0.15),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({
    required this.index,
    required this.label,
    required this.isActive,
    required this.isCompleted,
    required this.colorScheme,
  });

  final int index;
  final String label;
  final bool isActive;
  final bool isCompleted;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive || isCompleted
        ? colorScheme.primary
        : Colors.white.withValues(alpha: 0.1);
    final fgColor = isActive || isCompleted
        ? colorScheme.onPrimary
        : Colors.white.withValues(alpha: 0.65);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: bgColor,
          child: isCompleted
              ? Icon(Icons.check, size: 15, color: fgColor)
              : Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: fgColor,
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? colorScheme.onSurface
                    : colorScheme.onSurface.withValues(alpha: 0.65),
              ),
        ),
      ],
    );
  }
}
