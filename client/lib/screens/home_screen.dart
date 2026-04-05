import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tictactoe_client/config/theme.dart';
import 'package:tictactoe_client/providers/auth_provider.dart';
import 'package:tictactoe_client/providers/leaderboard_provider.dart';
import 'package:tictactoe_client/widgets/responsive_layout.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(leaderboardProvider.notifier).fetchMyStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final lbState = ref.watch(leaderboardProvider);
    final stats = lbState.myStats;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveLayout(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Welcome message
                Text(
                  'Hello, ${authState.username ?? 'Player'}!',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Player stats
                if (stats != null && stats.totalGames > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 32),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _StatChip(
                            label: 'W', value: '${stats.wins}', color: AppTheme.winColor),
                        const SizedBox(width: 12),
                        _StatChip(
                            label: 'L', value: '${stats.losses}', color: AppTheme.loseColor),
                        const SizedBox(width: 12),
                        _StatChip(
                            label: 'D', value: '${stats.draws}', color: AppTheme.drawColor),
                        if (stats.currentStreak > 0) ...[
                          const SizedBox(width: 12),
                          _StatChip(
                            label: '',
                            value: '${stats.currentStreak}',
                            color: Colors.orangeAccent,
                            icon: Icons.local_fire_department,
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 32),

                // Play Classic
                _MenuButton(
                  icon: Icons.play_arrow_rounded,
                  label: 'Play Classic',
                  color: AppTheme.xColor,
                  onTap: () => context.go('/matchmaking', extra: 'classic'),
                ),
                const SizedBox(height: 16),

                // Play Timed
                _MenuButton(
                  icon: Icons.timer,
                  label: 'Play Timed (30s)',
                  color: AppTheme.oColor,
                  onTap: () => context.go('/matchmaking', extra: 'timed'),
                ),
                const SizedBox(height: 16),

                // Play with Friend
                _MenuButton(
                  icon: Icons.people,
                  label: 'Play with Friend',
                  color: AppTheme.winColor,
                  onTap: () => context.go('/private'),
                ),
                const SizedBox(height: 16),

                // Leaderboard
                _MenuButton(
                  icon: Icons.leaderboard,
                  label: 'Leaderboard',
                  color: AppTheme.drawColor,
                  onTap: () => context.go('/leaderboard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData? icon;

  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 2),
          ],
          if (label.isNotEmpty) ...[
            Text(
              label,
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            value,
            style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MenuButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          child: Row(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              Icon(Icons.arrow_forward_ios, color: color, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
