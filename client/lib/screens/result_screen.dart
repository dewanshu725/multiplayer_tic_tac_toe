import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tictactoe_client/config/theme.dart';
import 'package:tictactoe_client/providers/leaderboard_provider.dart';
import 'package:tictactoe_client/providers/match_provider.dart';
import 'package:tictactoe_client/widgets/leaderboard_tile.dart';
import 'package:tictactoe_client/widgets/responsive_layout.dart';

class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key});

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(leaderboardProvider.notifier).fetchLeaderboard(limit: 5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(matchProvider);
    final lbState = ref.watch(leaderboardProvider);

    final iWon = gameState.iWon;
    final isDraw = gameState.isDraw;

    final String title;
    final Color titleColor;
    final IconData icon;

    if (iWon) {
      title = 'You Won!';
      titleColor = AppTheme.winColor;
      icon = Icons.emoji_events;
    } else if (isDraw) {
      title = "It's a Draw";
      titleColor = AppTheme.drawColor;
      icon = Icons.handshake;
    } else {
      title = 'You Lost';
      titleColor = AppTheme.loseColor;
      icon = Icons.sentiment_dissatisfied;
    }

    final myMark = gameState.myMark;
    final markLabel = myMark == 1 ? 'X' : 'O';
    final markColor = myMark == 1 ? AppTheme.xColor : AppTheme.oColor;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goHome(context, ref);
      },
      child: Scaffold(
        body: SafeArea(
          child: ResponsiveLayout(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: Column(
                children: [
                  const SizedBox(height: 24),

                  // Mark icon
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: markColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        markLabel,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                          color: markColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Result icon + title
                  Icon(icon, size: 40, color: titleColor),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: titleColor,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 32),

                  // Mini leaderboard
                  if (lbState.records.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Top Players',
                        style:
                            Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: Colors.white54,
                                ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...lbState.records
                        .take(5)
                        .map((entry) => LeaderboardTile(entry: entry)),
                    const SizedBox(height: 24),
                  ],

                  // Play Again
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ref.read(matchProvider.notifier).leaveMatch();
                        context.go('/matchmaking', extra: gameState.gameMode);
                      },
                      icon: const Icon(Icons.replay),
                      label: const Text('Play Again'),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Home
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _goHome(context, ref),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 32, vertical: 14),
                      ),
                      icon: const Icon(Icons.home),
                      label: const Text('Home'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _goHome(BuildContext context, WidgetRef ref) {
    ref.read(matchProvider.notifier).leaveMatch();
    context.go('/home');
  }
}
