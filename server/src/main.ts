// InitModule — Nakama entry point. Registers all handlers, RPCs, and hooks.

function InitModule(
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  initializer: nkruntime.Initializer
) {
  // 1. Register the authoritative match handler
  initializer.registerMatch('tictactoe', {
    matchInit,
    matchJoinAttempt,
    matchJoin,
    matchLoop,
    matchLeave,
    matchTerminate,
    matchSignal,
  });

  // 2. Register matchmaker matched hook
  initializer.registerMatchmakerMatched(onMatchmakerMatched);

  // 3. Register RPC functions
  initializer.registerRpc('find_match', findMatchRpc);
  initializer.registerRpc('create_private', createPrivateRpc);
  initializer.registerRpc('validate_match', validateMatchRpc);
  initializer.registerRpc('get_leaderboard', getLeaderboardRpc);

  // 4. Create leaderboard
  createLeaderboard(nk, logger);

  logger.info('Tic-Tac-Toe module loaded successfully');
}
