// Winning combinations (indices into flat 3x3 board)
const WIN_LINES: number[][] = [
  [0, 1, 2], [3, 4, 5], [6, 7, 8], // rows
  [0, 3, 6], [1, 4, 7], [2, 5, 8], // columns
  [0, 4, 8], [2, 4, 6],             // diagonals
];

interface WinResult {
  won: boolean;
  mark: number;
  line: number[];
}

function checkWin(board: number[]): WinResult | null {
  for (const line of WIN_LINES) {
    const [a, b, c] = line;
    if (board[a] !== 0 && board[a] === board[b] && board[b] === board[c]) {
      return { won: true, mark: board[a], line };
    }
  }
  return null;
}

function getOtherPlayer(
  state: MatchState,
  userId: string
): PlayerState | null {
  for (const id in state.players) {
    if (id !== userId) {
      return state.players[id];
    }
  }
  return null;
}
