import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/language_cards/presentation/cards/cards_page.dart';
import '../../features/language_cards/presentation/progress/progress_page.dart';

part 'app_router.g.dart';

const int _progressBranchIndex = 1;

/// Visit counter for the Progress tab. Incremented every time the user
/// switches *to* Progress from a different tab (re-taps of the active
/// tab don't count). ProgressPage keys its count-up animations by this
/// value so the roll-up re-fires on every fresh entry, not just the
/// first mount — research.md R13.
@Riverpod(keepAlive: true)
class ProgressVisitCount extends _$ProgressVisitCount {
  @override
  int build() => 0;

  void recordVisit() => state = state + 1;
}

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  return GoRouter(
    initialLocation: '/cards',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _ShellScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cards',
                builder: (context, state) => const CardsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progress',
                builder: (context, state) => const ProgressPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _ShellScaffold extends ConsumerWidget {
  const _ShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (i) {
          if (i == _progressBranchIndex &&
              navigationShell.currentIndex != _progressBranchIndex) {
            ref.read(progressVisitCountProvider.notifier).recordVisit();
          }
          navigationShell.goBranch(i);
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.style_outlined),
            activeIcon: Icon(Icons.style),
            label: 'Карточки',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_outlined),
            activeIcon: Icon(Icons.bar_chart),
            label: 'Прогресс',
          ),
        ],
      ),
    );
  }
}
