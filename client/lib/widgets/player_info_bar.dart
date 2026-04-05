import 'package:flutter/material.dart';
import 'package:tictactoe_client/config/theme.dart';
import 'package:tictactoe_client/models/game_state.dart';

class PlayerInfoBar extends StatelessWidget {
  final Map<String, PlayerInfo> players;
  final String? currentTurn;
  final String? myUserId;

  const PlayerInfoBar({
    super.key,
    required this.players,
    this.currentTurn,
    this.myUserId,
  });

  @override
  Widget build(BuildContext context) {
    // Sort so player X is on the left
    final sorted = players.values.toList()
      ..sort((a, b) => a.mark.compareTo(b.mark));

    if (sorted.length < 2) {
      return const SizedBox(
        height: 60,
        child: Center(
          child: Text(
            'Waiting for opponent...',
            style: TextStyle(color: Colors.white54),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: _PlayerTile(player: sorted[0], isActive: currentTurn == sorted[0].userId, isMe: sorted[0].userId == myUserId)),
        _VsIndicator(),
        Expanded(child: _PlayerTile(player: sorted[1], isActive: currentTurn == sorted[1].userId, isMe: sorted[1].userId == myUserId)),
      ],
    );
  }
}

class _PlayerTile extends StatelessWidget {
  final PlayerInfo player;
  final bool isActive;
  final bool isMe;

  const _PlayerTile({
    required this.player,
    required this.isActive,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final color = player.mark == 1 ? AppTheme.xColor : AppTheme.oColor;
    final markLabel = player.mark == 1 ? 'X' : 'O';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: isActive
            ? Border.all(color: color.withValues(alpha: 0.5), width: 2)
            : Border.all(color: Colors.transparent, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            markLabel,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isMe ? '${player.username} (you)' : player.username,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: isActive ? Colors.white : Colors.white54,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _VsIndicator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        'VS',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white24,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
