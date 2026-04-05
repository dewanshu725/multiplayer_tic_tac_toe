import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tictactoe_client/providers/match_provider.dart';
import 'package:tictactoe_client/providers/matchmaking_provider.dart';
import 'package:tictactoe_client/widgets/responsive_layout.dart';

class MatchmakingScreen extends ConsumerStatefulWidget {
  final String gameMode;
  const MatchmakingScreen({super.key, required this.gameMode});

  @override
  ConsumerState<MatchmakingScreen> createState() => _MatchmakingScreenState();
}

class _MatchmakingScreenState extends ConsumerState<MatchmakingScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(matchmakingProvider.notifier).startMatchmaking(widget.gameMode);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(matchmakingProvider, (prev, next) {
      if (next.status == MatchmakingStatus.matched &&
          (next.matchId != null || next.token != null)) {
        // Join the match, then navigate to game screen.
        // matchId may be null when only a token is provided (oneof).
        ref
            .read(matchProvider.notifier)
            .joinMatch(next.matchId ?? '', token: next.token)
            .then((_) {
          ref.read(matchmakingProvider.notifier).reset();
          if (context.mounted) context.go('/game');
        });
      }
    });

    final state = ref.watch(matchmakingProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        body: ResponsiveLayout(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated search indicator
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  state.status == MatchmakingStatus.matched
                      ? 'Opponent found!'
                      : 'Finding a random player...',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _gameModeLabel(widget.gameMode),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'It usually takes a few seconds.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white38,
                      ),
                ),
                if (state.status == MatchmakingStatus.error) ...[
                  const SizedBox(height: 16),
                  Text(
                    state.error ?? 'Something went wrong',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.redAccent,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 48),
                OutlinedButton(
                  onPressed: _cancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white54,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 14),
                  ),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _cancel() {
    ref.read(matchmakingProvider.notifier).cancelMatchmaking();
    if (context.mounted) context.go('/home');
  }

  String _gameModeLabel(String mode) {
    switch (mode) {
      case 'timed':
        return 'Timed Mode (30s per turn)';
      default:
        return 'Classic Mode';
    }
  }
}
