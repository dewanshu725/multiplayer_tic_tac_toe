enum GamePhase { waiting, playing, ended }

class PlayerInfo {
  final String userId;
  final String username;
  final int mark; // 1=X, 2=O

  const PlayerInfo({
    required this.userId,
    required this.username,
    required this.mark,
  });

  factory PlayerInfo.fromJson(String userId, Map<String, dynamic> json) {
    return PlayerInfo(
      userId: userId,
      username: json['username'] as String? ?? 'Player',
      mark: json['mark'] as int? ?? 0,
    );
  }
}

class GameState {
  final List<int> board; // length 9, 0=empty, 1=X, 2=O
  final String? currentTurn; // userId
  final String? myUserId;
  final int? myMark; // 1=X, 2=O
  final Map<String, PlayerInfo> players;
  final GamePhase phase;
  final String? winnerId; // userId or 'draw'
  final List<int>? winningLine;
  final String gameMode; // classic, timed
  final int? timerRemaining; // seconds left (timed mode)
  final int moveCount;
  final bool opponentDisconnected;

  const GameState({
    this.board = const [0, 0, 0, 0, 0, 0, 0, 0, 0],
    this.currentTurn,
    this.myUserId,
    this.myMark,
    this.players = const {},
    this.phase = GamePhase.waiting,
    this.winnerId,
    this.winningLine,
    this.gameMode = 'classic',
    this.timerRemaining,
    this.moveCount = 0,
    this.opponentDisconnected = false,
  });

  bool get isMyTurn => currentTurn == myUserId;
  bool get iWon => winnerId == myUserId;
  bool get isDraw => winnerId == 'draw';

  GameState copyWith({
    List<int>? board,
    String? currentTurn,
    String? myUserId,
    int? myMark,
    Map<String, PlayerInfo>? players,
    GamePhase? phase,
    String? winnerId,
    List<int>? winningLine,
    String? gameMode,
    int? timerRemaining,
    int? moveCount,
    bool? opponentDisconnected,
  }) {
    return GameState(
      board: board ?? this.board,
      currentTurn: currentTurn ?? this.currentTurn,
      myUserId: myUserId ?? this.myUserId,
      myMark: myMark ?? this.myMark,
      players: players ?? this.players,
      phase: phase ?? this.phase,
      winnerId: winnerId ?? this.winnerId,
      winningLine: winningLine ?? this.winningLine,
      gameMode: gameMode ?? this.gameMode,
      timerRemaining: timerRemaining ?? this.timerRemaining,
      moveCount: moveCount ?? this.moveCount,
      opponentDisconnected: opponentDisconnected ?? this.opponentDisconnected,
    );
  }
}
