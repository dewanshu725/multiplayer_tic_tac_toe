// Matchmaker matched hook — called when Nakama pairs two players
function onMatchmakerMatched(
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  matches: nkruntime.MatchmakerResult[]
): string {
  // Get game mode from first matched player's properties
  let gameMode: GameMode = 'classic';
  if (matches.length > 0 && matches[0].properties) {
    const props = matches[0].properties;
    const mode = props['game_mode'];
    if (mode === 'timed' || mode === 'classic') {
      gameMode = mode;
    }
  }

  // Create an authoritative match
  const matchId = nk.matchCreate('tictactoe', { gameMode });
  logger.info(
    'Matchmaker matched %d players. Created match: %s (mode: %s)',
    matches.length,
    matchId,
    gameMode
  );

  return matchId;
}
