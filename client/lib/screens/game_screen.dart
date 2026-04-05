import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tictactoe_client/models/game_state.dart';
import 'package:tictactoe_client/providers/match_provider.dart';
import 'package:tictactoe_client/widgets/board_widget.dart';
import 'package:tictactoe_client/widgets/player_info_bar.dart';
import 'package:tictactoe_client/widgets/responsive_layout.dart';
import 'package:tictactoe_client/widgets/timer_widget.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool _leftExplicitly = false;
  ProviderContainer? _container;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container ??= ProviderScope.containerOf(context);
  }

  @override
  void dispose() {
    if (!_leftExplicitly && _container != null) {
      final phase = _container!.read(matchProvider).phase;
      if (phase == GamePhase.playing || phase == GamePhase.waiting) {
        _container!.read(matchProvider.notifier).leaveMatch();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(matchProvider);

    // Navigate to result screen when game ends
    ref.listen(matchProvider, (prev, next) {
      if (prev?.phase != GamePhase.ended && next.phase == GamePhase.ended) {
        _leftExplicitly = true;
        context.go('/result');
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showLeaveDialog(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: ResponsiveLayout(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                children: [
                  // Player info bar
                  PlayerInfoBar(
                    players: gameState.players,
                    currentTurn: gameState.currentTurn,
                    myUserId: gameState.myUserId,
                  ),
                  const SizedBox(height: 16),

                  // Timer (timed mode only)
                  if (gameState.gameMode == 'timed' &&
                      gameState.timerRemaining != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TimerWidget(remaining: gameState.timerRemaining!),
                    ),

                  // Status text
                  _StatusText(gameState: gameState),
                  const SizedBox(height: 16),

                  // Disconnect banner
                  if (gameState.opponentDisconnected)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.wifi_off, color: Colors.amber, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Opponent disconnected. Waiting for them to rejoin...',
                              style: TextStyle(
                                  color: Colors.amber, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Board
                  Expanded(
                    child: Center(
                      child: BoardWidget(
                        board: gameState.board,
                        winningLine: gameState.winningLine,
                        isMyTurn: gameState.isMyTurn,
                        onCellTap: gameState.phase == GamePhase.playing
                            ? (index) =>
                                ref.read(matchProvider.notifier).makeMove(index)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showLeaveDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave game?'),
        content: const Text('You will forfeit the match if you leave now.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _leftExplicitly = true;
              ref.read(matchProvider.notifier).leaveMatch();
              context.go('/home');
            },
            child: const Text('Leave', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  final GameState gameState;
  const _StatusText({required this.gameState});

  @override
  Widget build(BuildContext context) {
    String text;
    Color color;

    switch (gameState.phase) {
      case GamePhase.waiting:
        text = 'Waiting for opponent...';
        color = Colors.white54;
      case GamePhase.playing:
        if (gameState.isMyTurn) {
          text = 'Your Turn';
          color = Colors.greenAccent;
        } else {
          text = "Opponent's Turn";
          color = Colors.white54;
        }
      case GamePhase.ended:
        if (gameState.iWon) {
          text = 'You Won!';
          color = Colors.greenAccent;
        } else if (gameState.isDraw) {
          text = "It's a Draw!";
          color = Colors.amber;
        } else {
          text = 'You Lost';
          color = Colors.redAccent;
        }
    }

    return Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
      textAlign: TextAlign.center,
    );
  }
}
