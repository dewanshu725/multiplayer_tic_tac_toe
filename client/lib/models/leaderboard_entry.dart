class LeaderboardEntry {
  final int rank;
  final String userId;
  final String username;
  final int score;
  final int wins;
  final int losses;
  final int draws;
  final int bestStreak;
  final bool isCurrentUser;

  const LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.username,
    required this.score,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.bestStreak,
    this.isCurrentUser = false,
  });

  factory LeaderboardEntry.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    return LeaderboardEntry(
      rank: json['rank'] as int? ?? 0,
      userId: json['userId'] as String? ?? '',
      username: json['username'] as String? ?? 'Unknown',
      score: json['score'] as int? ?? 0,
      wins: json['wins'] as int? ?? 0,
      losses: json['losses'] as int? ?? 0,
      draws: json['draws'] as int? ?? 0,
      bestStreak: json['bestStreak'] as int? ?? 0,
      isCurrentUser: json['userId'] == currentUserId,
    );
  }
}
