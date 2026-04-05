"use strict";
var LEADERBOARD_ID = 'global_wins';
var STATS_COLLECTION = 'player_stats';
var STATS_KEY = 'record';
function createLeaderboard(nk, logger) {
    try {
        nk.leaderboardCreate(LEADERBOARD_ID, false, // not authoritative-only
        "descending" /* nkruntime.SortOrder.DESCENDING */, "increment" /* nkruntime.Operator.INCREMENTAL */);
        logger.info('Leaderboard created: %s', LEADERBOARD_ID);
    }
    catch (e) {
        // Leaderboard may already exist — that's fine
        logger.info('Leaderboard already exists or error: %s', String(e));
    }
}
function getPlayerStats(nk, userId) {
    var defaultStats = {
        wins: 0,
        losses: 0,
        draws: 0,
        currentStreak: 0,
        bestStreak: 0,
        totalGames: 0,
    };
    try {
        var objects = nk.storageRead([
            {
                collection: STATS_COLLECTION,
                key: STATS_KEY,
                userId: userId,
            },
        ]);
        if (objects.length > 0 && objects[0].value) {
            return objects[0].value;
        }
    }
    catch (_a) {
        // No stats yet
    }
    return defaultStats;
}
function savePlayerStats(nk, userId, stats) {
    nk.storageWrite([
        {
            collection: STATS_COLLECTION,
            key: STATS_KEY,
            userId: userId,
            value: stats,
            permissionRead: 2, // public read
            permissionWrite: 0, // server only write
        },
    ]);
}
function submitLeaderboardScores(state, nk, logger) {
    if (state.winner === 'draw') {
        // Draw — update both players
        for (var userId in state.players) {
            var stats = getPlayerStats(nk, userId);
            stats.draws++;
            stats.currentStreak = 0;
            stats.totalGames++;
            savePlayerStats(nk, userId, stats);
        }
        logger.info('Leaderboard: draw recorded');
    }
    else if (state.winner) {
        var winnerId = state.winner;
        var winnerPlayer = state.players[winnerId];
        // Update winner
        var winnerStats = getPlayerStats(nk, winnerId);
        winnerStats.wins++;
        winnerStats.currentStreak++;
        winnerStats.bestStreak = Math.max(winnerStats.currentStreak, winnerStats.bestStreak);
        winnerStats.totalGames++;
        savePlayerStats(nk, winnerId, winnerStats);
        // Write to leaderboard
        nk.leaderboardRecordWrite(LEADERBOARD_ID, winnerId, winnerPlayer.username, 1);
        // Update loser
        var loserId = void 0;
        for (var id in state.players) {
            if (id !== winnerId) {
                loserId = id;
                break;
            }
        }
        if (loserId) {
            var loserStats = getPlayerStats(nk, loserId);
            loserStats.losses++;
            loserStats.currentStreak = 0;
            loserStats.totalGames++;
            savePlayerStats(nk, loserId, loserStats);
        }
        logger.info('Leaderboard: %s won', winnerPlayer.username);
    }
}
function getLeaderboardRpc(ctx, logger, nk, payload) {
    var limit = 20;
    var cursor;
    if (payload) {
        try {
            var input = JSON.parse(payload);
            if (input.limit)
                limit = Math.min(input.limit, 100);
            if (input.cursor)
                cursor = input.cursor;
        }
        catch (_a) {
            // Use defaults
        }
    }
    // Fetch leaderboard records
    var result = nk.leaderboardRecordsList(LEADERBOARD_ID, [], limit, cursor);
    // Enrich with stats
    var records = (result.records || []).map(function (record) {
        var stats = getPlayerStats(nk, record.ownerId);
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
    var ownerRecord = null;
    if (ctx.userId) {
        var ownerResult = nk.leaderboardRecordsList(LEADERBOARD_ID, [ctx.userId], 1);
        if (ownerResult.records && ownerResult.records.length > 0) {
            var r = ownerResult.records[0];
            var stats = getPlayerStats(nk, ctx.userId);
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
        records: records,
        ownerRecord: ownerRecord,
        nextCursor: result.nextCursor,
    });
}
// InitModule — Nakama entry point. Registers all handlers, RPCs, and hooks.
function InitModule(ctx, logger, nk, initializer) {
    // 1. Register the authoritative match handler
    initializer.registerMatch('tictactoe', {
        matchInit: matchInit,
        matchJoinAttempt: matchJoinAttempt,
        matchJoin: matchJoin,
        matchLoop: matchLoop,
        matchLeave: matchLeave,
        matchTerminate: matchTerminate,
        matchSignal: matchSignal,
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
// Authoritative match handler — the heart of the game logic
var matchInit = function (ctx, logger, nk, params) {
    var gameMode = params['gameMode'] || 'classic';
    var state = {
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
    var tickRate = gameMode === 'timed' ? 2 : 1;
    var label = {
        mode: gameMode,
        players: 0,
        open: true,
    };
    logger.info('Match created. Mode: %s, TickRate: %d', gameMode, tickRate);
    return {
        state: state,
        tickRate: tickRate,
        label: JSON.stringify(label),
    };
};
var matchJoinAttempt = function (ctx, logger, nk, dispatcher, tick, state, presence, metadata) {
    var s = state;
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
var matchJoin = function (ctx, logger, nk, dispatcher, tick, state, presences) {
    var _a, _b;
    var s = state;
    for (var _i = 0, presences_1 = presences; _i < presences_1.length; _i++) {
        var presence = presences_1[_i];
        var existing = s.players[presence.userId];
        if (existing) {
            // Reconnecting player — update presence reference, clear disconnect timer,
            // but keep their mark and don't increment playerCount.
            existing.presence = presence;
            delete s.disconnectTimers[presence.userId];
            // Notify the other player that opponent is back
            dispatcher.broadcastMessage(14 /* OpCode.PLAYER_JOINED */, JSON.stringify({
                userId: presence.userId,
                username: existing.username,
                mark: existing.mark,
            }));
            // Send current game state to the reconnecting player so their
            // client can rebuild the board, turn info, etc.
            if (s.phase === 'PLAYING') {
                var playersInfo = {};
                for (var uid in s.players) {
                    playersInfo[uid] = {
                        mark: s.players[uid].mark,
                        username: s.players[uid].username,
                    };
                }
                var startMsg = {
                    board: s.board,
                    currentTurn: s.currentTurn,
                    players: playersInfo,
                    gameMode: s.gameMode,
                    turnDuration: s.gameMode === 'timed' ? s.turnDuration : undefined,
                };
                dispatcher.broadcastMessage(10 /* OpCode.GAME_START */, JSON.stringify(startMsg), [presence] // only to the reconnecting player
                );
            }
            logger.info('Player reconnected: %s (%s) as %s', existing.username, presence.userId, existing.mark === 1 ? 'X' : 'O');
            continue;
        }
        // New player joining
        var mark = s.playerCount === 0 ? 1 : 2;
        var username = 'Player';
        try {
            var account = nk.accountGetId(presence.userId);
            username = ((_a = account.user) === null || _a === void 0 ? void 0 : _a.username) || ((_b = account.user) === null || _b === void 0 ? void 0 : _b.displayName) || 'Player';
        }
        catch (e) {
            logger.warn('Could not fetch account for %s', presence.userId);
        }
        s.players[presence.userId] = {
            presence: presence,
            mark: mark,
            username: username,
        };
        s.playerCount++;
        // Broadcast PLAYER_JOINED to all
        var joinMsg = {
            userId: presence.userId,
            username: username,
            mark: mark,
        };
        dispatcher.broadcastMessage(14 /* OpCode.PLAYER_JOINED */, JSON.stringify(joinMsg));
        logger.info('Player joined: %s (%s) as %s', username, presence.userId, mark === 1 ? 'X' : 'O');
    }
    // Update label to reflect current player count
    var updatedLabel = {
        mode: s.gameMode,
        players: s.playerCount,
        open: s.playerCount < 2,
    };
    dispatcher.matchLabelUpdate(JSON.stringify(updatedLabel));
    // If 2 players, start the game
    if (s.playerCount === 2) {
        s.phase = 'PLAYING';
        // X always goes first
        for (var userId in s.players) {
            if (s.players[userId].mark === 1) {
                s.currentTurn = userId;
                break;
            }
        }
        if (s.gameMode === 'timed') {
            s.turnTimer = Date.now();
        }
        // Build players map for the message
        var playersInfo = {};
        for (var userId in s.players) {
            playersInfo[userId] = {
                mark: s.players[userId].mark,
                username: s.players[userId].username,
            };
        }
        var startMsg = {
            board: s.board,
            currentTurn: s.currentTurn,
            players: playersInfo,
            gameMode: s.gameMode,
            turnDuration: s.gameMode === 'timed' ? s.turnDuration : undefined,
        };
        dispatcher.broadcastMessage(10 /* OpCode.GAME_START */, JSON.stringify(startMsg));
        logger.info('Game started! Mode: %s', s.gameMode);
    }
    return { state: s };
};
var matchLoop = function (ctx, logger, nk, dispatcher, tick, state, messages) {
    var s = state;
    // If game ended, keep match alive briefly for clients to process, then end
    if (s.phase === 'ENDED') {
        return { state: s };
    }
    // Only process game logic if playing
    if (s.phase === 'PLAYING') {
        // --- TIMER CHECK (timed mode) ---
        if (s.gameMode === 'timed' && s.turnTimer !== null && s.currentTurn) {
            var elapsed = (Date.now() - s.turnTimer) / 1000;
            var remaining = Math.ceil(s.turnDuration - elapsed);
            // Broadcast timer update
            var timerMsg = {
                remaining: Math.max(0, remaining),
                currentTurn: s.currentTurn,
            };
            dispatcher.broadcastMessage(16 /* OpCode.TIMER_UPDATE */, JSON.stringify(timerMsg));
            // Check timeout
            if (remaining <= 0) {
                var other = getOtherPlayer(s, s.currentTurn);
                if (other) {
                    s.winner = other.presence.userId;
                    s.phase = 'ENDED';
                    var overMsg = {
                        winner: other.presence.userId,
                        reason: 'timeout',
                        board: s.board,
                    };
                    dispatcher.broadcastMessage(12 /* OpCode.GAME_OVER */, JSON.stringify(overMsg));
                    submitLeaderboardScores(s, nk, logger);
                    logger.info('Game over: %s wins by timeout', other.username);
                }
                return { state: s };
            }
        }
        // --- DISCONNECT CHECK ---
        for (var userId in s.disconnectTimers) {
            var disconnectedAt = s.disconnectTimers[userId];
            if (Date.now() - disconnectedAt > 30000) {
                // 30 second grace period
                var other = getOtherPlayer(s, userId);
                if (other) {
                    s.winner = other.presence.userId;
                    s.phase = 'ENDED';
                    var overMsg = {
                        winner: other.presence.userId,
                        reason: 'forfeit',
                        board: s.board,
                    };
                    dispatcher.broadcastMessage(12 /* OpCode.GAME_OVER */, JSON.stringify(overMsg));
                    submitLeaderboardScores(s, nk, logger);
                    logger.info('Game over: %s wins by forfeit (opponent disconnected)', other.username);
                }
                return { state: s };
            }
        }
        // --- PROCESS MOVES ---
        for (var _i = 0, messages_1 = messages; _i < messages_1.length; _i++) {
            var message = messages_1[_i];
            if (message.opCode === 1 /* OpCode.MAKE_MOVE */) {
                processMakeMove(s, message, dispatcher, nk, logger);
            }
        }
    }
    return { state: s };
};
function processMakeMove(s, message, dispatcher, nk, logger) {
    var data;
    try {
        var bytes = new Uint8Array(message.data);
        var str = '';
        for (var i = 0; i < bytes.length; i++) {
            str += String.fromCharCode(bytes[i]);
        }
        data = JSON.parse(str);
    }
    catch (_a) {
        dispatcher.broadcastMessage(13 /* OpCode.MOVE_REJECTED */, JSON.stringify({ reason: 'Invalid message format' }), [message.sender]);
        return;
    }
    var senderId = message.sender.userId;
    var position = data.position;
    // Validate turn
    if (senderId !== s.currentTurn) {
        dispatcher.broadcastMessage(13 /* OpCode.MOVE_REJECTED */, JSON.stringify({ reason: 'Not your turn' }), [message.sender]);
        return;
    }
    // Validate position
    if (position < 0 || position > 8) {
        dispatcher.broadcastMessage(13 /* OpCode.MOVE_REJECTED */, JSON.stringify({ reason: 'Invalid position' }), [message.sender]);
        return;
    }
    // Validate cell empty
    if (s.board[position] !== 0) {
        dispatcher.broadcastMessage(13 /* OpCode.MOVE_REJECTED */, JSON.stringify({ reason: 'Cell already occupied' }), [message.sender]);
        return;
    }
    // Validate game still playing
    if (s.phase !== 'PLAYING') {
        dispatcher.broadcastMessage(13 /* OpCode.MOVE_REJECTED */, JSON.stringify({ reason: 'Game is not in progress' }), [message.sender]);
        return;
    }
    // Apply move
    s.board[position] = s.players[senderId].mark;
    s.moveCount++;
    // Check win
    var winResult = checkWin(s.board);
    if (winResult) {
        s.winner = senderId;
        s.winningLine = winResult.line;
        s.phase = 'ENDED';
        var overMsg = {
            winner: senderId,
            reason: 'win',
            board: s.board,
            winningLine: winResult.line,
        };
        dispatcher.broadcastMessage(12 /* OpCode.GAME_OVER */, JSON.stringify(overMsg));
        submitLeaderboardScores(s, nk, logger);
        logger.info('Game over: %s wins!', s.players[senderId].username);
        return;
    }
    // Check draw
    if (s.moveCount === 9) {
        s.winner = 'draw';
        s.phase = 'ENDED';
        var overMsg = {
            winner: 'draw',
            reason: 'draw',
            board: s.board,
        };
        dispatcher.broadcastMessage(12 /* OpCode.GAME_OVER */, JSON.stringify(overMsg));
        submitLeaderboardScores(s, nk, logger);
        logger.info('Game over: draw');
        return;
    }
    // Switch turn
    var other = getOtherPlayer(s, senderId);
    if (other) {
        s.currentTurn = other.presence.userId;
    }
    // Reset timer for timed mode
    if (s.gameMode === 'timed') {
        s.turnTimer = Date.now();
    }
    // Broadcast updated state
    var stateMsg = {
        board: s.board,
        currentTurn: s.currentTurn,
        moveCount: s.moveCount,
    };
    dispatcher.broadcastMessage(11 /* OpCode.GAME_STATE */, JSON.stringify(stateMsg));
}
var matchLeave = function (ctx, logger, nk, dispatcher, tick, state, presences) {
    var s = state;
    for (var _i = 0, presences_2 = presences; _i < presences_2.length; _i++) {
        var presence = presences_2[_i];
        logger.info('Player left: %s', presence.userId);
        if (s.phase === 'PLAYING') {
            // Start disconnect grace timer
            s.disconnectTimers[presence.userId] = Date.now();
            // Notify remaining player
            dispatcher.broadcastMessage(15 /* OpCode.OPPONENT_LEFT */, JSON.stringify({ userId: presence.userId }), null, presence // don't send to the leaver
            );
        }
        else if (s.phase === 'WAITING') {
            delete s.players[presence.userId];
            s.playerCount--;
            var label = {
                mode: s.gameMode,
                players: s.playerCount,
                open: true,
            };
            dispatcher.matchLabelUpdate(JSON.stringify(label));
        }
    }
    // If both players left, end match
    var remainingPresences = Object.keys(s.players).filter(function (id) { return !s.disconnectTimers[id]; });
    if (s.playerCount > 0 && remainingPresences.length === 0) {
        return null; // end match
    }
    return { state: s };
};
var matchTerminate = function (ctx, logger, nk, dispatcher, tick, state, graceSeconds) {
    var s = state;
    dispatcher.broadcastMessage(17 /* OpCode.SERVER_SHUTDOWN */, JSON.stringify({}));
    logger.info('Match terminated');
    return null;
};
var matchSignal = function (ctx, logger, nk, dispatcher, tick, state, data) {
    return { state: state, data: 'OK' };
};
// RPC functions for match creation and finding
function findMatchRpc(ctx, logger, nk, payload) {
    var gameMode = 'classic';
    if (payload) {
        try {
            var input = JSON.parse(payload);
            if (input.gameMode)
                gameMode = input.gameMode;
        }
        catch (_a) {
            // Use default
        }
    }
    // Try to find an open match with matching game mode
    var labelQuery = "+label.mode:".concat(gameMode, " +label.open:true");
    var matches = nk.matchList(10, true, labelQuery, 0, 1, null);
    if (matches.length > 0) {
        logger.info('Found existing match: %s for mode: %s', matches[0].matchId, gameMode);
        return JSON.stringify({ matchId: matches[0].matchId });
    }
    // No open match found — create one
    var matchId = nk.matchCreate('tictactoe', { gameMode: gameMode });
    logger.info('Created new match: %s for mode: %s', matchId, gameMode);
    return JSON.stringify({ matchId: matchId });
}
function validateMatchRpc(ctx, logger, nk, payload) {
    if (!payload) {
        throw Error('Match ID is required');
    }
    var matchId;
    try {
        var input = JSON.parse(payload);
        matchId = input.matchId;
    }
    catch (_a) {
        throw Error('Invalid payload');
    }
    if (!matchId) {
        throw Error('Match ID is required');
    }
    // Try to get the match using live data
    try {
        var match = nk.matchGet(matchId);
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
    }
    catch (e) {
        logger.warn('Match validation failed for %s: %s', matchId, e);
        return JSON.stringify({ valid: false, reason: 'Match not found' });
    }
}
function createPrivateRpc(ctx, logger, nk, payload) {
    var gameMode = 'classic';
    if (payload) {
        try {
            var input = JSON.parse(payload);
            if (input.gameMode)
                gameMode = input.gameMode;
        }
        catch (_a) {
            // Use default
        }
    }
    var matchId = nk.matchCreate('tictactoe', {
        gameMode: gameMode,
        private: 'true',
    });
    logger.info('Created private match: %s for mode: %s', matchId, gameMode);
    return JSON.stringify({ matchId: matchId });
}
// Matchmaker matched hook — called when Nakama pairs two players
function onMatchmakerMatched(ctx, logger, nk, matches) {
    // Get game mode from first matched player's properties
    var gameMode = 'classic';
    if (matches.length > 0 && matches[0].properties) {
        var props = matches[0].properties;
        var mode = props['game_mode'];
        if (mode === 'timed' || mode === 'classic') {
            gameMode = mode;
        }
    }
    // Create an authoritative match
    var matchId = nk.matchCreate('tictactoe', { gameMode: gameMode });
    logger.info('Matchmaker matched %d players. Created match: %s (mode: %s)', matches.length, matchId, gameMode);
    return matchId;
}
// Winning combinations (indices into flat 3x3 board)
var WIN_LINES = [
    [0, 1, 2], [3, 4, 5], [6, 7, 8], // rows
    [0, 3, 6], [1, 4, 7], [2, 5, 8], // columns
    [0, 4, 8], [2, 4, 6], // diagonals
];
function checkWin(board) {
    for (var _i = 0, WIN_LINES_1 = WIN_LINES; _i < WIN_LINES_1.length; _i++) {
        var line = WIN_LINES_1[_i];
        var a = line[0], b = line[1], c = line[2];
        if (board[a] !== 0 && board[a] === board[b] && board[b] === board[c]) {
            return { won: true, mark: board[a], line: line };
        }
    }
    return null;
}
function getOtherPlayer(state, userId) {
    for (var id in state.players) {
        if (id !== userId) {
            return state.players[id];
        }
    }
    return null;
}
