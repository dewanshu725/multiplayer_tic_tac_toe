import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tictactoe_client/providers/leaderboard_provider.dart';
import 'package:tictactoe_client/widgets/leaderboard_tile.dart';
import 'package:tictactoe_client/widgets/responsive_layout.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(leaderboardProvider.notifier).fetchLeaderboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(leaderboardProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaderboard'),
      ),
      body: ResponsiveLayout(
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : state.error != null
                ? _ErrorView(
                    error: state.error!,
                    onRetry: () => ref
                        .read(leaderboardProvider.notifier)
                        .fetchLeaderboard(),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref
                        .read(leaderboardProvider.notifier)
                        .fetchLeaderboard(),
                    child: state.records.isEmpty
                        ? _EmptyView()
                        : _LeaderboardList(state: state),
                  ),
      ),
    );
  }
}

class _LeaderboardList extends StatelessWidget {
  final LeaderboardState state;
  const _LeaderboardList({required this.state});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: state.records.length + (state.myRecord != null ? 1 : 0),
      itemBuilder: (context, index) {
        // If there's an owner record not already in the list, show it at the bottom
        if (index == state.records.length && state.myRecord != null) {
          final alreadyInList =
              state.records.any((r) => r.userId == state.myRecord!.userId);
          if (alreadyInList) return const SizedBox.shrink();
          return Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(color: Colors.white12),
              ),
              const Text(
                'Your Rank',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(height: 4),
              LeaderboardTile(entry: state.myRecord!),
            ],
          );
        }
        return LeaderboardTile(entry: state.records[index]);
      },
    );
  }
}

class _EmptyView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: 120),
        Icon(Icons.leaderboard_outlined, size: 64, color: Colors.white24),
        const SizedBox(height: 16),
        Text(
          'No scores yet',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white38,
              ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Play some games to get on the board!',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white24,
              ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(
              'Failed to load leaderboard',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
