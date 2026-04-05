import 'package:flutter/material.dart';
import 'package:tictactoe_client/config/theme.dart';
import 'package:tictactoe_client/models/leaderboard_entry.dart';

class LeaderboardTile extends StatelessWidget {
  final LeaderboardEntry entry;

  const LeaderboardTile({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final isMe = entry.isCurrentUser;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isMe
            ? AppTheme.xColor.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: isMe
            ? Border.all(color: AppTheme.xColor.withValues(alpha: 0.3))
            : null,
      ),
      child: Row(
        children: [
          // Rank
          SizedBox(
            width: 36,
            child: Text(
              _rankLabel(entry.rank),
              style: TextStyle(
                fontSize: entry.rank <= 3 ? 18 : 14,
                fontWeight: FontWeight.bold,
                color: _rankColor(entry.rank),
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 12),

          // Username + W/L
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.username,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: isMe ? Colors.white : Colors.white70,
                        fontWeight: isMe ? FontWeight.w600 : FontWeight.normal,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.wins}W / ${entry.losses}L / ${entry.draws}D',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white38,
                      ),
                ),
              ],
            ),
          ),

          // Streak
          if (entry.bestStreak > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department,
                      color: Colors.orangeAccent, size: 16),
                  const SizedBox(width: 2),
                  Text(
                    '${entry.bestStreak}',
                    style: const TextStyle(
                      color: Colors.orangeAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

          // Score
          Text(
            '${entry.score}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.winColor,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }

  String _rankLabel(int rank) {
    return switch (rank) {
      1 => '\u{1F947}', // gold medal emoji (won't display unless user requests, but fallback is fine)
      2 => '\u{1F948}',
      3 => '\u{1F949}',
      _ => '#$rank',
    };
  }

  Color _rankColor(int rank) {
    return switch (rank) {
      1 => const Color(0xFFFFD700),
      2 => const Color(0xFFC0C0C0),
      3 => const Color(0xFFCD7F32),
      _ => Colors.white54,
    };
  }
}
