import 'package:flutter/material.dart';

import '../../../domain/entities/answer.dart';

/// Last-N answers shown as a horizontal row of ✓/✗ icons in
/// chronological order. Spec US3 Acceptance Scenario 3.
class RecentAnswersRow extends StatelessWidget {
  const RecentAnswersRow({
    super.key,
    required this.history,
    this.maxItems = 10,
  });

  final List<Answer> history;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const SizedBox.shrink();
    }
    // Take the last `maxItems` while preserving chronological order.
    final visible = history.length <= maxItems
        ? history
        : history.sublist(history.length - maxItems);
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final a in visible)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Icon(
              a == Answer.right ? Icons.check_circle : Icons.cancel,
              color: a == Answer.right
                  ? Colors.green.shade600
                  : theme.colorScheme.error,
              size: 20,
            ),
          ),
      ],
    );
  }
}
