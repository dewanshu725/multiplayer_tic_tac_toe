// RPC functions for match creation and finding

function findMatchRpc(
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  payload: string
): string {
  let gameMode: GameMode = 'classic';

  if (payload) {
    try {
      const input = JSON.parse(payload);
      if (input.gameMode) gameMode = input.gameMode;
    } catch {
      // Use default
    }
  }

  // Try to find an open match with matching game mode
  const labelQuery = `+label.mode:${gameMode} +label.open:true`;
  const matches = nk.matchList(10, true, labelQuery, 0, 1, null);

  if (matches.length > 0) {
    logger.info(
      'Found existing match: %s for mode: %s',
      matches[0].matchId,
      gameMode
    );
    return JSON.stringify({ matchId: matches[0].matchId });
  }

  // No open match found — create one
  const matchId = nk.matchCreate('tictactoe', { gameMode });
  logger.info(
    'Created new match: %s for mode: %s',
    matchId,
    gameMode
  );
  return JSON.stringify({ matchId });
}

function validateMatchRpc(
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  payload: string
): string {
  if (!payload) {
    throw Error('Match ID is required');
  }

  let matchId: string;
  try {
    const input = JSON.parse(payload);
    matchId = input.matchId;
  } catch {
    throw Error('Invalid payload');
  }

  if (!matchId) {
    throw Error('Match ID is required');
  }

  // Try to get the match using live data
  try {
    const match = nk.matchGet(matchId);
    if (!match) {
      return JSON.stringify({ valid: false, reason: 'Match not found' });
    }

    // Use match.size (live connected presence count) instead of the label
    // which can become stale. A match is joinable when fewer than 2 players
    // are currently connected — this covers both the WAITING case (1 player
    // waiting for opponent) and the PLAYING case (1 player disconnected,
    // reconnection allowed within the 30s grace period).
    if (match.size >= 2) {
      return JSON.stringify({ valid: false, reason: 'Match is full' });
    }

    return JSON.stringify({ valid: true });
  } catch (e) {
    logger.warn('Match validation failed for %s: %s', matchId, e);
    return JSON.stringify({ valid: false, reason: 'Match not found' });
  }
}

function createPrivateRpc(
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  payload: string
): string {
  let gameMode: GameMode = 'classic';

  if (payload) {
    try {
      const input = JSON.parse(payload);
      if (input.gameMode) gameMode = input.gameMode;
    } catch {
      // Use default
    }
  }

  const matchId = nk.matchCreate('tictactoe', {
    gameMode,
    private: 'true',
  });
  logger.info(
    'Created private match: %s for mode: %s',
    matchId,
    gameMode
  );
  return JSON.stringify({ matchId });
}
