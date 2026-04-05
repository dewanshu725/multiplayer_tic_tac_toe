// OpCodes — must mirror server/src/types.ts
class OpCode {
  OpCode._();

  // Client → Server
  static const int makeMove = 1;
  static const int requestRematch = 2;

  // Server → Client
  static const int gameStart = 10;
  static const int gameState = 11;
  static const int gameOver = 12;
  static const int moveRejected = 13;
  static const int playerJoined = 14;
  static const int opponentLeft = 15;
  static const int timerUpdate = 16;
  static const int serverShutdown = 17;
}
