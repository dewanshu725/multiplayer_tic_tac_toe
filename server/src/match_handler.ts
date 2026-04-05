// Authoritative match handler — the heart of the game logic

const matchInit: nkruntime.MatchInitFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  params: { [key: string]: string }
): { state: nkruntime.MatchState; tickRate: number; label: string } {
  const gameMode: GameMode =
    (params['gameMode'] as GameMode) || 'classic';

  const state: MatchState = {
    board: [0, 0, 0, 0, 0, 0, 0, 0, 0],
    moveCount: 0,
    players: {},
    playerCount: 0,
    phase: 'WAITING',
    currentTurn: null,
    winner: null,
    winningLine: null,
    gameMode: gameMode,
    turnDuration: gameMode === 'timed' ? 30 : 0,
    turnTimer: null,
    disconnectTimers: {},
  };

  const tickRate = gameMode === 'timed' ? 2 : 1;

  const label: MatchLabel = {
    mode: gameMode,
    players: 0,
    open: true,
  };

  logger.info('Match created. Mode: %s, TickRate: %d', gameMode, tickRate);

  return {
    state,
    tickRate,
    label: JSON.stringify(label),
  };
};

const matchJoinAttempt: nkruntime.MatchJoinAttemptFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  dispatcher: nkruntime.MatchDispatcher,
  tick: number,
  state: nkruntime.MatchState,
  presence: nkruntime.Presence,
  metadata: { [key: string]: string }
): {
  state: nkruntime.MatchState;
  accept: boolean;
  rejectMessage?: string;
} | null {
  const s = state as MatchState;

  // Allow reconnection: if a player disconnected during an active game
  // and is trying to rejoin within the 30s grace period, let them in.
  if (s.phase === 'PLAYING') {
    if (s.disconnectTimers[presence.userId]) {
      return { state: s, accept: true };
    }
    return { state: s, accept: false, rejectMessage: 'Game already started' };
  }

  if (s.phase !== 'WAITING') {
    return { state: s, accept: false, rejectMessage: 'Game already started' };
  }
  if (s.playerCount >= 2) {
    return { state: s, accept: false, rejectMessage: 'Room is full' };
  }

  return { state: s, accept: true };
};

const matchJoin: nkruntime.MatchJoinFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  dispatcher: nkruntime.MatchDispatcher,
  tick: number,
  state: nkruntime.MatchState,
  presences: nkruntime.Presence[]
): { state: nkruntime.MatchState } | null {
  const s = state as MatchState;

  for (const presence of presences) {
    const existing = s.players[presence.userId];

    if (existing) {
      // Reconnecting player — update presence reference, clear disconnect timer,
      // but keep their mark and don't increment playerCount.
      existing.presence = presence;
      delete s.disconnectTimers[presence.userId];

      // Notify the other player that opponent is back
      dispatcher.broadcastMessage(
        OpCode.PLAYER_JOINED,
        JSON.stringify({
          userId: presence.userId,
          username: existing.username,
          mark: existing.mark,
        } as PlayerJoinedMessage)
      );

      // Send current game state to the reconnecting player so their
      // client can rebuild the board, turn info, etc.
      if (s.phase === 'PLAYING') {
        const playersInfo: {
          [userId: string]: { mark: number; username: string };
        } = {};
        for (const uid in s.players) {
          playersInfo[uid] = {
            mark: s.players[uid].mark,
            username: s.players[uid].username,
          };
        }

        const startMsg: GameStartMessage = {
          board: s.board,
          currentTurn: s.currentTurn!,
          players: playersInfo,
          gameMode: s.gameMode,
          turnDuration:
            s.gameMode === 'timed' ? s.turnDuration : undefined,
        };
        dispatcher.broadcastMessage(
          OpCode.GAME_START,
          JSON.stringify(startMsg),
          [presence] // only to the reconnecting player
        );
      }

      logger.info(
        'Player reconnected: %s (%s) as %s',
        existing.username,
        presence.userId,
        existing.mark === 1 ? 'X' : 'O'
      );
      continue;
    }

    // New player joining
    const mark = s.playerCount === 0 ? 1 : 2;

    let username = 'Player';
    try {
      const account = nk.accountGetId(presence.userId);
      username = account.user?.username || account.user?.displayName || 'Player';
    } catch (e) {
      logger.warn('Could not fetch account for %s', presence.userId);
    }

    s.players[presence.userId] = {
      presence,
      mark,
      username,
    };
    s.playerCount++;

    // Broadcast PLAYER_JOINED to all
    const joinMsg: PlayerJoinedMessage = {
      userId: presence.userId,
      username,
      mark,
    };
    dispatcher.broadcastMessage(
      OpCode.PLAYER_JOINED,
      JSON.stringify(joinMsg)
    );

    logger.info(
      'Player joined: %s (%s) as %s',
      username,
      presence.userId,
      mark === 1 ? 'X' : 'O'
    );
  }

  // Update label to reflect current player count
  const updatedLabel: MatchLabel = {
    mode: s.gameMode,
    players: s.playerCount,
    open: s.playerCount < 2,
  };
  dispatcher.matchLabelUpdate(JSON.stringify(updatedLabel));

  // If 2 players, start the game
  if (s.playerCount === 2) {
    s.phase = 'PLAYING';

    // X always goes first
    for (const userId in s.players) {
      if (s.players[userId].mark === 1) {
        s.currentTurn = userId;
        break;
      }
    }

    if (s.gameMode === 'timed') {
      s.turnTimer = Date.now();
    }

    // Build players map for the message
    const playersInfo: {
      [userId: string]: { mark: number; username: string };
    } = {};
    for (const userId in s.players) {
      playersInfo[userId] = {
        mark: s.players[userId].mark,
        username: s.players[userId].username,
      };
    }

    const startMsg: GameStartMessage = {
      board: s.board,
      currentTurn: s.currentTurn!,
      players: playersInfo,
      gameMode: s.gameMode,
      turnDuration:
        s.gameMode === 'timed' ? s.turnDuration : undefined,
    };
    dispatcher.broadcastMessage(
      OpCode.GAME_START,
      JSON.stringify(startMsg)
    );

    logger.info('Game started! Mode: %s', s.gameMode);
  }

  return { state: s };
};

const matchLoop: nkruntime.MatchLoopFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  dispatcher: nkruntime.MatchDispatcher,
  tick: number,
  state: nkruntime.MatchState,
  messages: nkruntime.MatchMessage[]
): { state: nkruntime.MatchState } | null {
  const s = state as MatchState;

  // If game ended, keep match alive briefly for clients to process, then end
  if (s.phase === 'ENDED') {
    return { state: s };
  }

  // Only process game logic if playing
  if (s.phase === 'PLAYING') {
    // --- TIMER CHECK (timed mode) ---
    if (s.gameMode === 'timed' && s.turnTimer !== null && s.currentTurn) {
      const elapsed = (Date.now() - s.turnTimer) / 1000;
      const remaining = Math.ceil(s.turnDuration - elapsed);

      // Broadcast timer update
      const timerMsg: TimerUpdateMessage = {
        remaining: Math.max(0, remaining),
        currentTurn: s.currentTurn,
      };
      dispatcher.broadcastMessage(
        OpCode.TIMER_UPDATE,
        JSON.stringify(timerMsg)
      );

      // Check timeout
      if (remaining <= 0) {
        const other = getOtherPlayer(s, s.currentTurn);
        if (other) {
          s.winner = other.presence.userId;
          s.phase = 'ENDED';

          const overMsg: GameOverMessage = {
            winner: other.presence.userId,
            reason: 'timeout',
            board: s.board,
          };
          dispatcher.broadcastMessage(
            OpCode.GAME_OVER,
            JSON.stringify(overMsg)
          );

          submitLeaderboardScores(s, nk, logger);
          logger.info(
            'Game over: %s wins by timeout',
            other.username
          );
        }
        return { state: s };
      }
    }

    // --- DISCONNECT CHECK ---
    for (const userId in s.disconnectTimers) {
      const disconnectedAt = s.disconnectTimers[userId];
      if (Date.now() - disconnectedAt > 30000) {
        // 30 second grace period
        const other = getOtherPlayer(s, userId);
        if (other) {
          s.winner = other.presence.userId;
          s.phase = 'ENDED';

          const overMsg: GameOverMessage = {
            winner: other.presence.userId,
            reason: 'forfeit',
            board: s.board,
          };
          dispatcher.broadcastMessage(
            OpCode.GAME_OVER,
            JSON.stringify(overMsg)
          );

          submitLeaderboardScores(s, nk, logger);
          logger.info('Game over: %s wins by forfeit (opponent disconnected)', other.username);
        }
        return { state: s };
      }
    }

    // --- PROCESS MOVES ---
    for (const message of messages) {
      if (message.opCode === OpCode.MAKE_MOVE) {
        processMakeMove(s, message, dispatcher, nk, logger);
      }
    }
  }

  return { state: s };
};

function processMakeMove(
  s: MatchState,
  message: nkruntime.MatchMessage,
  dispatcher: nkruntime.MatchDispatcher,
  nk: nkruntime.Nakama,
  logger: nkruntime.Logger
): void {
  let data: MakeMoveMessage;
  try {
    const bytes = new Uint8Array(message.data);
    let str = '';
    for (let i = 0; i < bytes.length; i++) {
      str += String.fromCharCode(bytes[i]);
    }
    data = JSON.parse(str) as MakeMoveMessage;
  } catch {
    dispatcher.broadcastMessage(
      OpCode.MOVE_REJECTED,
      JSON.stringify({ reason: 'Invalid message format' } as MoveRejectedMessage),
      [message.sender]
    );
    return;
  }

  const senderId = message.sender.userId;
  const position = data.position;

  // Validate turn
  if (senderId !== s.currentTurn) {
    dispatcher.broadcastMessage(
      OpCode.MOVE_REJECTED,
      JSON.stringify({ reason: 'Not your turn' } as MoveRejectedMessage),
      [message.sender]
    );
    return;
  }

  // Validate position
  if (position < 0 || position > 8) {
    dispatcher.broadcastMessage(
      OpCode.MOVE_REJECTED,
      JSON.stringify({ reason: 'Invalid position' } as MoveRejectedMessage),
      [message.sender]
    );
    return;
  }

  // Validate cell empty
  if (s.board[position] !== 0) {
    dispatcher.broadcastMessage(
      OpCode.MOVE_REJECTED,
      JSON.stringify({ reason: 'Cell already occupied' } as MoveRejectedMessage),
      [message.sender]
    );
    return;
  }

  // Validate game still playing
  if (s.phase !== 'PLAYING') {
    dispatcher.broadcastMessage(
      OpCode.MOVE_REJECTED,
      JSON.stringify({ reason: 'Game is not in progress' } as MoveRejectedMessage),
      [message.sender]
    );
    return;
  }

  // Apply move
  s.board[position] = s.players[senderId].mark;
  s.moveCount++;

  // Check win
  const winResult = checkWin(s.board);
  if (winResult) {
    s.winner = senderId;
    s.winningLine = winResult.line;
    s.phase = 'ENDED';

    const overMsg: GameOverMessage = {
      winner: senderId,
      reason: 'win',
      board: s.board,
      winningLine: winResult.line,
    };
    dispatcher.broadcastMessage(
      OpCode.GAME_OVER,
      JSON.stringify(overMsg)
    );

    submitLeaderboardScores(s, nk, logger);
    logger.info(
      'Game over: %s wins!',
      s.players[senderId].username
    );
    return;
  }

  // Check draw
  if (s.moveCount === 9) {
    s.winner = 'draw';
    s.phase = 'ENDED';

    const overMsg: GameOverMessage = {
      winner: 'draw',
      reason: 'draw',
      board: s.board,
    };
    dispatcher.broadcastMessage(
      OpCode.GAME_OVER,
      JSON.stringify(overMsg)
    );

    submitLeaderboardScores(s, nk, logger);
    logger.info('Game over: draw');
    return;
  }

  // Switch turn
  const other = getOtherPlayer(s, senderId);
  if (other) {
    s.currentTurn = other.presence.userId;
  }

  // Reset timer for timed mode
  if (s.gameMode === 'timed') {
    s.turnTimer = Date.now();
  }

  // Broadcast updated state
  const stateMsg: GameStateMessage = {
    board: s.board,
    currentTurn: s.currentTurn!,
    moveCount: s.moveCount,
  };
  dispatcher.broadcastMessage(
    OpCode.GAME_STATE,
    JSON.stringify(stateMsg)
  );
}

const matchLeave: nkruntime.MatchLeaveFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  dispatcher: nkruntime.MatchDispatcher,
  tick: number,
  state: nkruntime.MatchState,
  presences: nkruntime.Presence[]
): { state: nkruntime.MatchState } | null {
  const s = state as MatchState;

  for (const presence of presences) {
    logger.info('Player left: %s', presence.userId);

    if (s.phase === 'PLAYING') {
      // Start disconnect grace timer
      s.disconnectTimers[presence.userId] = Date.now();

      // Notify remaining player
      dispatcher.broadcastMessage(
        OpCode.OPPONENT_LEFT,
        JSON.stringify({ userId: presence.userId }),
        null,
        presence // don't send to the leaver
      );
    } else if (s.phase === 'WAITING') {
      delete s.players[presence.userId];
      s.playerCount--;

      const label: MatchLabel = {
        mode: s.gameMode,
        players: s.playerCount,
        open: true,
      };
      dispatcher.matchLabelUpdate(JSON.stringify(label));
    }
  }

  // If both players left, end match
  const remainingPresences = Object.keys(s.players).filter(
    (id) => !s.disconnectTimers[id]
  );
  if (s.playerCount > 0 && remainingPresences.length === 0) {
    return null; // end match
  }

  return { state: s };
};

const matchTerminate: nkruntime.MatchTerminateFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  dispatcher: nkruntime.MatchDispatcher,
  tick: number,
  state: nkruntime.MatchState,
  graceSeconds: number
): { state: nkruntime.MatchState } | null {
  const s = state as MatchState;

  dispatcher.broadcastMessage(
    OpCode.SERVER_SHUTDOWN,
    JSON.stringify({})
  );

  logger.info('Match terminated');
  return null;
};

const matchSignal: nkruntime.MatchSignalFunction = function (
  ctx: nkruntime.Context,
  logger: nkruntime.Logger,
  nk: nkruntime.Nakama,
  dispatcher: nkruntime.MatchDispatcher,
  tick: number,
  state: nkruntime.MatchState,
  data: string
): { state: nkruntime.MatchState; data?: string } | null {
  return { state, data: 'OK' };
};
