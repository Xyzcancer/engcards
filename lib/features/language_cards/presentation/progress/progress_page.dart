import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../di/session_providers.dart';
import 'motivation.dart';
import 'widgets/accuracy_gauge.dart';
import 'widgets/recent_answers_row.dart';

class ProgressPage extends ConsumerWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    // Tab-entry counter — TweenAnimationBuilders are keyed by this so
    // count-up re-fires on every fresh entry to the Progress tab,
    // not only on first mount (R13).
    final visit = ref.watch(progressVisitCountProvider);
    final theme = Theme.of(context);
    final motivation = motivationFor(session.accuracy);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Прогресс'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(child: AccuracyGauge(accuracy: session.accuracy)),
              const SizedBox(height: 16),
              SizedBox(
                height: 24,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: Text(
                      motivation ?? '',
                      key: ValueKey(motivation ?? '__empty__'),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: theme.colorScheme.primary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 32,
                child: Center(
                  child: RecentAnswersRow(history: session.history),
                ),
              ),
              if (session.history.isEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Сыграй первую карточку, чтобы увидеть прогресс',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _AnimatedStatRow(
                visit: visit,
                fieldKey: 'streak-current',
                icon: Icons.local_fire_department_outlined,
                label: 'Текущий стрик',
                value: session.currentStreak,
              ),
              _AnimatedStatRow(
                visit: visit,
                fieldKey: 'streak-best',
                icon: Icons.emoji_events_outlined,
                label: 'Лучший стрик за сессию',
                value: session.bestStreak,
              ),
              _AnimatedStatRow(
                visit: visit,
                fieldKey: 'correct',
                icon: Icons.check_circle_outline,
                label: 'Правильно',
                value: session.correctCount,
              ),
              _AnimatedStatRow(
                visit: visit,
                fieldKey: 'wrong',
                icon: Icons.cancel_outlined,
                label: 'Неправильно',
                value: session.wrongCount,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedStatRow extends StatelessWidget {
  const _AnimatedStatRow({
    required this.visit,
    required this.fieldKey,
    required this.icon,
    required this.label,
    required this.value,
  });

  final int visit;
  final String fieldKey;
  final IconData icon;
  final String label;
  final int value;

  static const Duration _countUpDuration = Duration(milliseconds: 400);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: theme.textTheme.bodyLarge),
          ),
          TweenAnimationBuilder<int>(
            // Key by (visit, fieldKey) so the animation re-fires from 0
            // every time the user re-enters the Progress tab.
            key: ValueKey('$fieldKey-$visit'),
            duration: _countUpDuration,
            tween: IntTween(begin: 0, end: value),
            builder: (context, v, _) => Text(
              '$v',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
