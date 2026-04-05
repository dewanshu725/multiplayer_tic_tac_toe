import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nakama/nakama.dart';
import 'package:tictactoe_client/models/game_state.dart';
import 'package:tictactoe_client/services/auth_service.dart';
import 'package:tictactoe_client/services/match_service.dart';
import 'package:tictactoe_client/utils/opcodes.dart';

class MatchNotifier extends Notifier<GameState> {
  StreamSubscription<MatchData>? _dataSub;
  StreamSubscription<MatchPresenceEvent>? _presenceSub;

  @override
  GameState build() => const GameState();

  /// Join a match and start listening for server messages.
  Future<void> joinMatch(String matchId, {String? token}) async {
    final myUserId = AuthService.instance.userId;
    if (myUserId == null) throw StateError('Not authenticated');

    // Reset state BEFORE joining so we're ready to receive messages
    state = GameState(myUserId: myUserId);

    // Attach listeners BEFORE joining — the server broadcasts GAME_START
    // immediately when the 2nd player joins, so we must be listening already.
    _dataSub?.cancel();
    _dataSub = MatchService.instance.onMatchData.listen(_onMatchData);

    _presenceSub?.cancel();
    _presenceSub =
        MatchService.instance.onMatchPresence.listen(_onMatchPresence);

    await MatchService.instance.joinMatch(matchId, token: token);
  }

  void _onMatchData(MatchData matchData) {
    if (matchData.data == null) return;

    final json = jsonDecode(utf8.decode(matchData.data!));

    switch (matchData.opCode) {
      case OpCode.gameStart:
        _handleGameStart(json as Map<String, dynamic>);
      case OpCode.gameState:
        _handleGameState(json as Map<String, dynamic>);
      case OpCode.gameOver:
        _handleGameOver(json as Map<String, dynamic>);
      case OpCode.playerJoined:
        _handlePlayerJoined(json as Map<String, dynamic>);
      case OpCode.opponentLeft:
        _handleOpponentLeft(json as Map<String, dynamic>);
      case OpCode.timerUpdate:
        _handleTimerUpdate(json as Map<String, dynamic>);
      case OpCode.moveRejected:
        // Could show a toast — for now just log
        break;
      case OpCode.serverShutdown:
        state = state.copyWith(phase: GamePhase.ended);
      default:
        break;
    }
  }

  void _handleGameStart(Map<String, dynamic> data) {
    final playersJson = data['players'] as Map<String, dynamic>;
    final players = <String, PlayerInfo>{};

    for (final entry in playersJson.entries) {
      final playerData = entry.value as Map<String, dynamic>;
      players[entry.key] = PlayerInfo(
        userId: entry.key,
        username: playerData['username'] as String? ?? 'Player',
        mark: playerData['mark'] as int? ?? 0,
      );
    }

    final myMark = players[state.myUserId]?.mark;

    state = state.copyWith(
      board: List<int>.from(data['board'] as List),
      currentTurn: data['currentTurn'] as String?,
      players: players,
      myMark: myMark,
      phase: GamePhase.playing,
      gameMode: data['gameMode'] as String? ?? 'classic',
    );
  }

  void _handleGameState(Map<String, dynamic> data) {
    state = state.copyWith(
      board: List<int>.from(data['board'] as List),
      currentTurn: data['currentTurn'] as String?,
      moveCount: data['moveCount'] as int? ?? state.moveCount,
    );
  }

  void _handleGameOver(Map<String, dynamic> data) {
    state = state.copyWith(
      board: List<int>.from(data['board'] as List),
      winnerId: data['winner'] as String?,
      winningLine: data['winningLine'] != null
          ? List<int>.from(data['winningLine'] as List)
          : null,
      phase: GamePhase.ended,
    );
  }

  void _handlePlayerJoined(Map<String, dynamic> data) {
    final userId = data['userId'] as String;
    final player = PlayerInfo(
      userId: userId,
      username: data['username'] as String? ?? 'Player',
      mark: data['mark'] as int? ?? 0,
    );
    final updatedPlayers = Map<String, PlayerInfo>.from(state.players);
    updatedPlayers[userId] = player;

    state = state.copyWith(
      players: updatedPlayers,
      opponentDisconnected: false,
    );
  }

  void _handleOpponentLeft(Map<String, dynamic> data) {
    // The server will handle the forfeit after the 30s grace period.
    // We flag it so the UI can show a disconnect indicator.
    state = state.copyWith(opponentDisconnected: true);
  }

  void _handleTimerUpdate(Map<String, dynamic> data) {
    state = state.copyWith(
      timerRemaining: data['remaining'] as int?,
    );
  }

  void _onMatchPresence(MatchPresenceEvent event) {
    // Could track who's still connected for UI indicators.
  }

  /// Send a move.
  void makeMove(int position) {
    if (state.phase != GamePhase.playing) return;
    if (!state.isMyTurn) return;
    if (state.board[position] != 0) return;
    MatchService.instance.sendMove(position);
  }

  /// Leave the current match and clean up.
  Future<void> leaveMatch() async {
    _dataSub?.cancel();
    _dataSub = null;
    _presenceSub?.cancel();
    _presenceSub = null;
    await MatchService.instance.leaveMatch();
    state = const GameState();
  }
}

final matchProvider = NotifierProvider<MatchNotifier, GameState>(
  MatchNotifier.new,
);
