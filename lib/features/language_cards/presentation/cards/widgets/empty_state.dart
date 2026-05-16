import 'package:flutter/material.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.onRestart});

  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.celebration_outlined, size: 96),
          const SizedBox(height: 24),
          Text(
            'Колода пройдена',
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Загляни в «Прогресс», чтобы увидеть итог сессии',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          FilledButton.icon(
            key: const ValueKey('restart_button'),
            icon: const Icon(Icons.refresh),
            label: const Text('Начать заново'),
            onPressed: onRestart,
          ),
        ],
      ),
    );
  }
}
