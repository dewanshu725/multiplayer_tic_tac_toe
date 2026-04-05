import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tictactoe_client/models/leaderboard_entry.dart';
import 'package:tictactoe_client/services/leaderboard_service.dart';

class LeaderboardState {
  final List<LeaderboardEntry> records;
  final LeaderboardEntry? myRecord;
  final PlayerStats? myStats;
  final bool isLoading;
  final String? error;

  const LeaderboardState({
    this.records = const [],
    this.myRecord,
    this.myStats,
    this.isLoading = false,
    this.error,
  });

  LeaderboardState copyWith({
    List<LeaderboardEntry>? records,
    LeaderboardEntry? myRecord,
    PlayerStats? myStats,
    bool? isLoading,
    String? error,
  }) {
    return LeaderboardState(
      records: records ?? this.records,
      myRecord: myRecord ?? this.myRecord,
      myStats: myStats ?? this.myStats,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class LeaderboardNotifier extends Notifier<LeaderboardState> {
  @override
  LeaderboardState build() => const LeaderboardState();

  /// Fetch full leaderboard.
  Future<void> fetchLeaderboard({int limit = 20}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final result =
          await LeaderboardService.instance.fetchLeaderboard(limit: limit);
      state = state.copyWith(
        records: result.records,
        myRecord: result.ownerRecord,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  /// Fetch just the current player's stats (for home screen).
  Future<void> fetchMyStats() async {
    try {
      final stats = await LeaderboardService.instance.fetchPlayerStats();
      state = state.copyWith(myStats: stats);
    } catch (_) {
      // Non-critical — stats may not exist yet
    }
  }
}

final leaderboardProvider =
    NotifierProvider<LeaderboardNotifier, LeaderboardState>(
  LeaderboardNotifier.new,
);
