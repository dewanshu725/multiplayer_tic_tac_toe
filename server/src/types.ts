// OpCodes — must mirror client/lib/utils/opcodes.dart
const enum OpCode {
  // Client → Server
  MAKE_MOVE = 1,
  REQUEST_REMATCH = 2,

  // Server → Client
  GAME_START = 10,
  GAME_STATE = 11,
  GAME_OVER = 12,
  MOVE_REJECTED = 13,
  PLAYER_JOINED = 14,
  OPPONENT_LEFT = 15,
  TIMER_UPDATE = 16,
  SERVER_SHUTDOWN = 17,
}

type GameMode = 'classic' | 'timed';
type GamePhase = 'WAITING' | 'PLAYING' | 'ENDED';

interface PlayerState {
  presence: nkruntime.Presence;
  mark: number; // 1 = X, 2 = O
  username: string;
}

interface MatchState {
  // Board
  board: number[]; // 0=empty, 1=X, 2=O — length 9
  moveCount: number;

  // Players
  players: { [userId: string]: PlayerState };
  playerCount: number;

  // Game flow
  phase: GamePhase;
  currentTurn: string | null; // userId
  winner: string | null; // userId or 'draw'
  winningLine: number[] | null;

  // Timer (timed mode)
  gameMode: GameMode;
  turnDuration: number; // seconds
  turnTimer: number | null; // Date.now() when turn started

  // Disconnect tracking
  disconnectTimers: { [userId: string]: number }; // timestamp of disconnect
}

interface MatchLabel {
  mode: GameMode;
  players: number;
  open: boolean;
}

// Message payloads
interface MakeMoveMessage {
  position: number;
}

interface GameStartMessage {
  board: number[];
  currentTurn: string;
  players: { [userId: string]: { mark: number; username: string } };
  gameMode: GameMode;
  turnDuration?: number;
}

interface GameStateMessage {
  board: number[];
  currentTurn: string;
  moveCount: number;
}

interface GameOverMessage {
  winner: string;
  reason: 'win' | 'draw' | 'timeout' | 'forfeit';
  board: number[];
  winningLine?: number[];
}

interface TimerUpdateMessage {
  remaining: number;
  currentTurn: string;
}

interface PlayerJoinedMessage {
  userId: string;
  username: string;
  mark: number;
}

interface MoveRejectedMessage {
  reason: string;
}
