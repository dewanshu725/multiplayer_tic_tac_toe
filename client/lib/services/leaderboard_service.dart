import 'dart:convert';

import 'package:tictactoe_client/models/leaderboard_entry.dart';
import 'package:tictactoe_client/services/auth_service.dart';
import 'package:tictactoe_client/services/nakama_service.dart';

class PlayerStats {
  final int wins;
  final int losses;
  final int draws;
  final int currentStreak;
  final int bestStreak;
  final int totalGames;

  const PlayerStats({
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.totalGames = 0,
  });

  factory PlayerStats.fromJson(Map<String, dynamic> json) {
    return PlayerStats(
      wins: json['wins'] as int? ?? 0,
      losses: json['losses'] as int? ?? 0,
      draws: json['draws'] as int? ?? 0,
      currentStreak: json['currentStreak'] as int? ?? 0,
      bestStreak: json['bestStreak'] as int? ?? 0,
      totalGames: json['totalGames'] as int? ?? 0,
    );
  }
}

class LeaderboardResult {
  final List<LeaderboardEntry> records;
  final LeaderboardEntry? ownerRecord;
  final String? nextCursor;

  const LeaderboardResult({
    this.records = const [],
    this.ownerRecord,
    this.nextCursor,
  });
}

class LeaderboardService {
  LeaderboardService._();
  static final LeaderboardService instance = LeaderboardService._();

  /// Fetch the global leaderboard via RPC.
  Future<LeaderboardResult> fetchLeaderboard({int limit = 20}) async {
    final session = await AuthService.instance.getValidSession();

    final response = await NakamaService.instance.client.rpc(
      session: session,
      id: 'get_leaderboard',
      payload: jsonEncode({'limit': limit}),
    );

    if (response == null || response.isEmpty) {
      return const LeaderboardResult();
    }

    final json = jsonDecode(response) as Map<String, dynamic>;
    final currentUserId = session.userId;

    final records = (json['records'] as List?)
            ?.map((r) => LeaderboardEntry.fromJson(
                  r as Map<String, dynamic>,
                  currentUserId: currentUserId,
                ))
            .toList() ??
        [];

    LeaderboardEntry? ownerRecord;
    if (json['ownerRecord'] != null) {
      ownerRecord = LeaderboardEntry.fromJson(
        json['ownerRecord'] as Map<String, dynamic>,
        currentUserId: currentUserId,
      );
    }

    return LeaderboardResult(
      records: records,
      ownerRecord: ownerRecord,
      nextCursor: json['nextCursor'] as String?,
    );
  }

  /// Fetch the current player's stats from Nakama storage.
  Future<PlayerStats> fetchPlayerStats() async {
    final session = await AuthService.instance.getValidSession();

    final response = await NakamaService.instance.client.rpc(
      session: session,
      id: 'get_leaderboard',
      payload: jsonEncode({'limit': 1}),
    );

    if (response == null || response.isEmpty) {
      return const PlayerStats();
    }

    final json = jsonDecode(response) as Map<String, dynamic>;

    if (json['ownerRecord'] != null) {
      final r = json['ownerRecord'] as Map<String, dynamic>;
      return PlayerStats(
        wins: r['wins'] as int? ?? 0,
        losses: r['losses'] as int? ?? 0,
        draws: r['draws'] as int? ?? 0,
        bestStreak: r['bestStreak'] as int? ?? 0,
      );
    }

    return const PlayerStats();
  }
}
