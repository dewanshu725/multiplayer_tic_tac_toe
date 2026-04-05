const LEADERBOARD_ID = 'global_wins';
const STATS_COLLECTION = 'player_stats';
const STATS_KEY = 'record';

interface PlayerStats {
  wins: number;
  losses: number;
  draws: number;
  currentStreak: number;
  bestStreak: number;
  totalGames: number;
}

function createLeaderboard(
  nk: nkruntime.Nakama,
  logger: nkruntime.Logger
): void {
  try {
    nk.leaderboardCreate(
      LEADERBOARD_ID,
      false, // not authoritative-only
      nkruntime.SortOrder.DESCENDING,
      nkruntime.Operator.INCREMENTAL
    );
    logger.info('Leaderboard created: %s', LEADERBOARD_ID);
  } catch (e) {
    // Leaderboard may already exist — that's fine
    logger.info('Leaderboard already exists or error: %s', String(e));
  }
}

function getPlayerStats(
  nk: nkruntime.Nakama,
  userId: string
): PlayerStats {
  const defaultStats: PlayerStats = {
    wins: 0,
    losses: 0,
    draws: 0,
    currentStreak: 0,
    bestStreak: 0,
    totalGames: 0,
  };

  try {
    const objects = nk.storageRead([
      {
        collection: STATS_COLLECTION,
        key: STATS_KEY,
        userId: userId,
      },
    ]);
    if (objects.length > 0 && objects[0].value) {
      return objects[0].value as PlayerStats;
    }
  } catch {
    // No stats yet
  }

  return defaultStats;
}

function savePlayerStats(
  nk: nkruntime.Nakama,
  userId: string,
  stats: PlayerStats
): void {
  nk.storageWrite([
    {
      collection: STATS_COLLECTION,
      key: STATS_KEY,
      userId: userId,
      value: stats as unknown as { [key: string]: unknown },
      permissionRead: 2, // public read
      permissionWrite: 0, // server only write
    },
  ]);
}

function submitLeaderboardScores(
  state: MatchState,
  nk: nkruntime.Nakama,
  logger: nkruntime.Logger
): void {
  if (state.winner === 'draw') {
    // Draw — update both players
    for (const userId in state.players) {
      const stats = getPlayerStats(nk, userId);
      stats.draws++;
      stats.currentStreak = 0;
      stats.totalGames++;
      savePlayerStats(nk, userId, stats);
    }
    logger.info('Leaderboard: draw recorded');
  } else if (state.winner) {
    const winnerId = state.winner;
    const winnerPlayer = state.players[winnerId];

    // Update winner
    const winnerStats = getPlayerStats(nk, winnerId);
    winnerStats.wins++;
    winnerStats.currentStreak++;
    winnerStats.bestStreak = Math.max(
      winnerStats.currentStreak,
      winnerStats.bestStreak
    );
    winnerStats.totalGames++;
    savePlayerStats(nk, winnerId, winnerStats);

    // Write to leaderboard
    nk.leaderboardRecordWrite(
      LEADERBOARD_ID,
      winnerId,
      winnerPlayer.username,
      1
    );

    // Update loser
    let loserId: string | undefined;
    for (const id in state.players) {
      if (id !== winnerId) {
        loserId = id;
        break;
      }
    }
    if (loserId) {
      const loserStats = getPlayerStats(nk, loserId);
      loserStats.losses++;
      loserStats.currentStreak = 0;
      loserStats.totalGames++;
      savePlayerStats(nk, loserId, loserStats);
    }

    logger.info('Leaderboard: %s won', winnerPlayer.username);
  }
}

function getLeaderboardRpc(
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  payload: string
): string {
  let limit = 20;
  let cursor: string | undefined;

  if (payload) {
    try {
      const input = JSON.parse(payload);
      if (input.limit) limit = Math.min(input.limit, 100);
      if (input.cursor) cursor = input.cursor;
    } catch {
      // Use defaults
    }
  }

  // Fetch leaderboard records
  const result = nk.leaderboardRecordsList(
    LEADERBOARD_ID,
    [],
    limit,
    cursor
  );

  // Enrich with stats
  const records = (result.records || []).map((record) => {
    const stats = getPlayerStats(nk, record.ownerId);
    return {
      rank: record.rank,
      userId: record.ownerId,
      username: record.username,
      score: record.score,
      wins: stats.wins,
      losses: stats.losses,
      draws: stats.draws,
      bestStreak: stats.bestStreak,
    };
  });

  // Fetch caller's own record
  let ownerRecord = null;
  if (ctx.userId) {
    const ownerResult = nk.leaderboardRecordsList(
      LEADERBOARD_ID,
      [ctx.userId],
      1
    );
    if (ownerResult.records && ownerResult.records.length > 0) {
      const r = ownerResult.records[0];
      const stats = getPlayerStats(nk, ctx.userId);
      ownerRecord = {
        rank: r.rank,
        userId: r.ownerId,
        username: r.username,
        score: r.score,
        wins: stats.wins,
        losses: stats.losses,
        draws: stats.draws,
        bestStreak: stats.bestStreak,
      };
    }
  }

  return JSON.stringify({
    records,
    ownerRecord,
    nextCursor: result.nextCursor,
  });
}
