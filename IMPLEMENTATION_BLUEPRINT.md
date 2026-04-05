# Multiplayer Tic-Tac-Toe — Full Implementation Blueprint

> **Stack**: Flutter (Dart) Client + Nakama (TypeScript Runtime) Server  
> **Platforms**: Web, Android, iOS — single codebase  
> **Deployment**: VPS Ubuntu Server with Docker Compose (server + web hosting)  
> **Scope**: All core requirements + all bonus features (Concurrent Games, Leaderboard, Timer Mode)

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Project Structure](#2-project-structure)
3. [Nakama Server — TypeScript Runtime](#3-nakama-server--typescript-runtime)
4. [Flutter Client — Screens & Navigation](#4-flutter-client--screens--navigation)
5. [Feature Breakdown & Implementation Plan](#5-feature-breakdown--implementation-plan)
6. [Data Models & OpCodes](#6-data-models--opcodes)
7. [Deployment Plan](#7-deployment-plan)
8. [Testing Strategy](#8-testing-strategy)
9. [Implementation Phases & Timeline](#9-implementation-phases--timeline)
10. [README Template](#10-readme-template)
11. [Appendix A: Nakama Dart SDK Methods](#appendix-a-key-nakama-dart-sdk-methods)
12. [Appendix B: Nakama TypeScript Runtime Methods](#appendix-b-key-nakama-typescript-runtime-methods)
13. [Appendix C: Sequence Diagrams](#appendix-c-sequence-diagrams)
14. [Appendix D: Cross-Platform Reference (Web / Android / iOS)](#appendix-d-cross-platform-reference-web--android--ios)

---

## 1. Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────────┐
│                           VPS Ubuntu Server                              │
│  ┌──────────────┐   ┌──────────────────┐   ┌────────────────────────┐   │
│  │  PostgreSQL   │◄──│   Nakama Server   │   │        Nginx           │   │
│  │  (Database)   │   │  (Game Logic TS)  │◄──│  - SSL Termination     │   │
│  └──────────────┘   │                    │   │  - Reverse Proxy       │   │
│                     │  - Auth            │   │  - Flutter Web Host    │   │
│                     │  - Match Handler   │   │    (/var/www/ttt)      │   │
│                     │  - Matchmaker      │   │  - CORS Headers        │   │
│                     │  - Leaderboard     │   └───────┬────────────────┘   │
│                     │  - RPC Functions   │           │                    │
│                     └──────────────────┘            │                    │
└──────────────────────────────────────────────────────┼────────────────────┘
                                                       │
                                           HTTPS / WSS │
                                                       │
          ┌────────────────────────────────────────────┼──────────────┐
          │                                            │              │
    ┌─────┴──────┐      ┌────────────┐      ┌─────────┴──────┐
    │  Flutter    │      │  Flutter   │      │   Flutter      │
    │  Web App    │      │  Android   │      │   iOS App      │
    │  (Browser)  │      │  App       │      │                │
    │             │      │            │      │                │
    │ REST + WSS  │      │ gRPC + WSS │      │  gRPC + WSS   │
    └─────────────┘      └────────────┘      └────────────────┘
```

> **Platform Protocol Difference**: The Nakama Dart SDK automatically uses
> REST/HTTP for web builds (since gRPC is not natively supported in browsers)
> and gRPC for Android/iOS. WebSocket is used for realtime on all platforms.
> This is handled transparently by the SDK — no conditional code needed.

### Key Architectural Decisions

1. **Server-Authoritative**: All game logic (move validation, win detection, turn management, timer enforcement) runs on the Nakama server via TypeScript match handlers. The client is a "dumb terminal" that sends intents and renders state.

2. **Authoritative Multiplayer (not Client-Relayed)**: We use `nk.matchCreate()` with a registered match handler, NOT client-relayed matches. This prevents cheating and ensures game state integrity.

3. **Communication Flow**:
   - Client → Server: Player sends a move via `socket.sendMatchData(matchId, opCode, data)`
   - Server validates → updates state → broadcasts new state to all clients via `dispatcher.broadcastMessage(opCode, data)`
   - Client receives state update → re-renders UI

4. **State Management**: Riverpod for Flutter state management — clean separation of Nakama service layer from UI.

5. **Matchmaking**: Nakama's built-in matchmaker with custom properties for game mode selection (classic vs timed).

6. **Multi-Platform (Web + Android + iOS)**:
   - Single Flutter codebase targets all three platforms.
   - The Nakama Dart SDK handles protocol differences internally: **REST/HTTP on web**, **gRPC on mobile** — zero conditional code needed in the app layer.
   - WebSocket transport for realtime features works identically on all platforms.
   - **Responsive/adaptive UI**: Design mobile-first, then ensure the web layout scales properly for desktop viewports (constrain max-width, center the game board).
   - **Authentication**: Device auth works on mobile; on web we use a generated UUID stored in browser `localStorage` (via `shared_preferences` web support) as a persistent device ID.
   - **Web deployment**: Flutter web build is hosted as static files on the **same VPS** via Nginx, alongside the Nakama server. No separate hosting needed.
   - **Mobile deployment**: APK for Android (direct distribution or Play Store), IPA for iOS (TestFlight or App Store).

---

## 2. Project Structure

### 2.1 Monorepo Layout

```
tictactoe/
├── server/                          # Nakama TypeScript runtime
│   ├── src/
│   │   ├── main.ts                  # InitModule — registers all handlers
│   │   ├── match_handler.ts         # Authoritative match handler (core game logic)
│   │   ├── match_rpc.ts             # RPC functions (find_match, create_match)
│   │   ├── matchmaker.ts            # Matchmaker matched hook
│   │   ├── leaderboard.ts           # Leaderboard setup & score submission RPCs
│   │   ├── timer.ts                 # Timer logic (integrated into match handler)
│   │   ├── types.ts                 # Shared types, interfaces, enums
│   │   └── utils.ts                 # Helper functions (win check, board utils)
│   ├── package.json
│   ├── tsconfig.json
│   ├── build/                       # Compiled JS output (index.js)
│   └── local.yml                    # Nakama server config
│
├── client/                          # Flutter app (Web + Android + iOS)
│   ├── lib/
│   │   ├── main.dart                # App entry point, routing
│   │   ├── config/
│   │   │   ├── app_config.dart      # Server URLs, keys, constants
│   │   │   ├── theme.dart           # App theme (dark gaming theme)
│   │   │   └── routes.dart          # Named routes
│   │   ├── services/
│   │   │   ├── nakama_service.dart   # Nakama client & socket wrapper
│   │   │   ├── auth_service.dart     # Authentication logic
│   │   │   ├── match_service.dart    # Match joining, data sending/receiving
│   │   │   └── leaderboard_service.dart # Leaderboard API calls
│   │   ├── providers/
│   │   │   ├── auth_provider.dart    # Auth state (session, user)
│   │   │   ├── match_provider.dart   # Match state (board, turn, players)
│   │   │   ├── matchmaking_provider.dart # Matchmaking state
│   │   │   └── leaderboard_provider.dart # Leaderboard data
│   │   ├── models/
│   │   │   ├── game_state.dart       # Local representation of server game state
│   │   │   ├── player.dart           # Player model
│   │   │   └── leaderboard_entry.dart # Leaderboard record model
│   │   ├── screens/
│   │   │   ├── splash_screen.dart    # Auto-auth + loading
│   │   │   ├── nickname_screen.dart  # "Who are you?" → set display name
│   │   │   ├── home_screen.dart      # Main menu (Play, Leaderboard)
│   │   │   ├── matchmaking_screen.dart # "Finding a random player..."
│   │   │   ├── game_screen.dart      # The tic-tac-toe board + game UI
│   │   │   ├── result_screen.dart    # Win/Lose/Draw + leaderboard snippet
│   │   │   └── leaderboard_screen.dart # Full leaderboard view
│   │   ├── widgets/
│   │   │   ├── board_widget.dart     # 3×3 grid with tap handlers
│   │   │   ├── cell_widget.dart      # Individual X/O cell with animation
│   │   │   ├── player_info_bar.dart  # Shows both players, whose turn
│   │   │   ├── timer_widget.dart     # Countdown timer display
│   │   │   ├── leaderboard_tile.dart # Single leaderboard row
│   │   │   ├── responsive_layout.dart # Responsive wrapper for web/desktop
│   │   │   └── loading_overlay.dart  # Reusable loading spinner
│   │   └── utils/
│   │       ├── opcodes.dart          # OpCode constants (mirrors server)
│   │       ├── platform_utils.dart   # Platform detection & device ID generation
│   │       └── extensions.dart       # Dart extension helpers
│   ├── web/
│   │   ├── index.html               # Web entry — set title, favicon, PWA manifest
│   │   ├── manifest.json            # PWA manifest for installable web app
│   │   ├── favicon.png              # Browser tab icon
│   │   └── icons/                   # PWA icons (192x192, 512x512)
│   ├── android/
│   │   └── app/src/main/
│   │       └── AndroidManifest.xml  # Internet permission (already default)
│   ├── ios/
│   │   └── Runner/
│   │       ├── Info.plist           # iOS permissions, display name
│   │       └── Assets.xcassets/     # App icons for iOS
│   ├── pubspec.yaml
│   └── assets/                      # Fonts, icons, sounds
│
├── docker-compose.yml               # Orchestrates Nakama + Postgres + Nginx
├── nginx/
│   └── default.conf                 # Reverse proxy + Flutter web static hosting
├── data/
│   └── modules/                     # Mounted into Nakama container (compiled JS)
├── web-build/                       # Flutter web build output (served by Nginx)
├── .env                             # Environment variables (keys, secrets)
└── README.md                        # Project documentation
```

### 2.2 Flutter Dependencies (pubspec.yaml)

```yaml
dependencies:
  flutter:
    sdk: flutter
  nakama: ^1.3.0              # Official Nakama Dart client (REST on web, gRPC on mobile)
  flutter_riverpod: ^2.5.0    # State management
  go_router: ^14.0.0          # Declarative routing (supports web URL strategy)
  shared_preferences: ^2.2.0  # Persist session tokens (localStorage on web, native on mobile)
  uuid: ^4.0.0                # Generate device IDs for auth
  google_fonts: ^6.0.0        # Typography
  audioplayers: ^5.0.0        # Sound effects (optional — works on web/mobile)
  lottie: ^3.0.0              # Animations (optional)
  intl: ^0.19.0               # Formatting
  flutter_web_plugins:        # Web platform support
    sdk: flutter
  url_strategy: ^0.2.0        # Remove # from web URLs (path-based routing)
```

> **Web-specific notes**:
> - `shared_preferences` on web uses `localStorage` under the hood — perfect for storing the
>   generated device UUID and session tokens.
> - `audioplayers` supports web via HTML5 Audio — sound effects work cross-platform.
> - `go_router` supports web URL strategy natively, enabling deep linking and clean URLs.
> - `nakama` SDK uses `dio` (REST) on web, `grpc` on mobile — this is automatic, no
>   `kIsWeb` checks needed in app code for networking.

### 2.3 Platform-Specific Configuration

#### Web (`web/index.html`)
```html
<!-- Key additions to default Flutter web/index.html -->
<head>
  <title>Tic-Tac-Toe Multiplayer</title>
  <meta name="description" content="Real-time multiplayer Tic-Tac-Toe">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <link rel="manifest" href="manifest.json">
  <!-- Prevent right-click context menu for a game-like feel -->
  <style>body { overflow: hidden; margin: 0; }</style>
</head>
```

#### Android (`android/app/src/main/AndroidManifest.xml`)
```xml
<!-- Internet permission is included by default in Flutter. Ensure these are present: -->
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
```

#### iOS (`ios/Runner/Info.plist`)
```xml
<!-- Allow non-TLS connections during development (remove for production) -->
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsArbitraryLoads</key>
  <true/>  <!-- Set to false in production; use only SSL -->
</dict>
```

### 2.4 Nakama Server Dependencies (package.json)

```json
{
  "name": "tictactoe-nakama",
  "scripts": {
    "build": "npx tsc && npx rollup -c"
  },
  "devDependencies": {
    "typescript": "^5.0.0",
    "rollup": "^4.0.0",
    "@rollup/plugin-commonjs": "^25.0.0",
    "@rollup/plugin-node-resolve": "^15.0.0",
    "@rollup/plugin-typescript": "^11.0.0",
    "tslib": "^2.6.0",
    "nakama-runtime": "^1.32.0"
  }
}
```

---

## 3. Nakama Server — TypeScript Runtime

### 3.1 main.ts — InitModule (Entry Point)

This is the single entry point Nakama looks for. It registers everything.

```
InitModule(ctx, logger, nk, initializer):
  1. Register the match handler:       initializer.registerMatch('tictactoe', { ... })
  2. Register matchmaker matched hook:  initializer.registerMatchmakerMatched(onMatchmakerMatched)
  3. Register RPC functions:
     - 'find_match'        → findMatchRpc       (client calls to enter matchmaking or join)
     - 'create_private'    → createPrivateRpc    (create a private room with code)
     - 'get_leaderboard'   → getLeaderboardRpc   (fetch leaderboard data)
  4. Create leaderboard (if not exists):
     - nk.leaderboardCreate('tictactoe_wins', false, 'best', 'set', 'alltime', ...)
     - nk.leaderboardCreate('tictactoe_streaks', false, 'best', 'set', 'alltime', ...)
```

### 3.2 match_handler.ts — The Heart of the Game

The authoritative match handler implements these lifecycle callbacks:

#### 3.2.1 `matchInit`

```
Called when match is first created.

Input:  ctx, logger, nk, params (from matchCreate)
Output: { state, tickRate, label }

Logic:
  - Initialize game state:
    state = {
      board: [0,0,0, 0,0,0, 0,0,0],   // 0=empty, 1=X, 2=O
      players: {},                       // map<userId, { presence, mark, username }>
      playerCount: 0,
      currentTurn: null,                 // userId of whose turn it is
      phase: 'WAITING',                  // WAITING | PLAYING | ENDED
      winner: null,                      // userId or 'draw'
      gameMode: params.gameMode || 'classic',  // 'classic' | 'timed'
      turnTimer: null,                   // timestamp when current turn started
      turnDuration: 30,                  // seconds per turn (timed mode)
      winningLine: null,                 // [indices] for UI highlight
      moveCount: 0,
    }
  - Set tickRate:
    - classic mode: 1 tick/sec (just for connection monitoring)
    - timed mode:  2 ticks/sec (for timer checking)
  - Set label: JSON.stringify({ mode: gameMode, players: 0, open: true })
  - Return { state, tickRate, label }
```

#### 3.2.2 `matchJoinAttempt`

```
Called when a player tries to join.

Logic:
  - If state.phase !== 'WAITING' → reject (game already started)
  - If state.playerCount >= 2     → reject (room full)
  - Accept the join
```

#### 3.2.3 `matchJoin`

```
Called after successful join.

Logic:
  - For each new presence:
    - Assign mark: first player = 'X' (1), second = 'O' (2)
    - Store in state.players[presence.userId] = { presence, mark, username }
    - Increment state.playerCount
    - Broadcast OpCode.PLAYER_JOINED to all with player info
  
  - If state.playerCount === 2:
    - state.phase = 'PLAYING'
    - state.currentTurn = player with mark 'X' (X always goes first)
    - If timed mode: state.turnTimer = Date.now()
    - Update label: { mode, players: 2, open: false }
    - Broadcast OpCode.GAME_START with full game state:
      {
        board, currentTurn, players (both with marks),
        gameMode, turnDuration (if timed)
      }
```

#### 3.2.4 `matchLoop` (Tick)

```
Called every tick (1-2 times per second).

Logic:
  - If state.phase !== 'PLAYING' → return state (no-op)
  
  - TIMER CHECK (timed mode only):
    - elapsed = (Date.now() - state.turnTimer) / 1000
    - If elapsed >= state.turnDuration:
      → Current player forfeits their turn (or loses, depending on rules)
      → Set winner to the OTHER player
      → state.phase = 'ENDED'
      → Broadcast OpCode.GAME_OVER with { winner, reason: 'timeout' }
      → Call submitLeaderboardScores(state, nk)
      → return null (end match) — OR keep alive for rematch
    
    - Broadcast OpCode.TIMER_UPDATE every tick with remaining seconds
      (client uses this to sync timer display)
  
  - DISCONNECT CHECK:
    - If a player disconnected > 30 seconds ago, forfeit them
  
  - return state
```

#### 3.2.5 `matchLeave`

```
Called when a player disconnects.

Logic:
  - If state.phase === 'PLAYING':
    - Start a disconnect grace timer (store timestamp)
    - After grace period (handled in matchLoop), forfeit the leaver
    - Broadcast OpCode.OPPONENT_LEFT to remaining player
  
  - If state.phase === 'WAITING':
    - Remove player from state
    - Decrement playerCount
  
  - If both players leave:
    - return null (end match)
```

#### 3.2.6 `matchLoop` — Processing Moves (via message queue)

```
Within matchLoop, process any incoming messages from the messages parameter.

For each message with OpCode.MAKE_MOVE:
  1. Parse data: { position } (0-8, index on the board)
  2. VALIDATE:
     a. Is it this player's turn? (message.sender.userId === state.currentTurn)
     b. Is the position valid? (0 <= position <= 8)
     c. Is the cell empty? (state.board[position] === 0)
     d. Is the game still playing? (state.phase === 'PLAYING')
     → If any fail: send OpCode.MOVE_REJECTED to sender with reason
  
  3. APPLY MOVE:
     - state.board[position] = state.players[sender.userId].mark
     - state.moveCount++
  
  4. CHECK WIN:
     - Call checkWin(state.board) → returns { won: bool, line: [i,j,k] }
     - If won:
       - state.winner = sender.userId
       - state.winningLine = line
       - state.phase = 'ENDED'
       - Broadcast OpCode.GAME_OVER { winner, winningLine, board, reason: 'win' }
       - Call submitLeaderboardScores(state, nk)
  
  5. CHECK DRAW:
     - If state.moveCount === 9 and no winner:
       - state.winner = 'draw'
       - state.phase = 'ENDED'
       - Broadcast OpCode.GAME_OVER { winner: 'draw', board, reason: 'draw' }
       - Call submitLeaderboardScores(state, nk)
  
  6. SWITCH TURN:
     - state.currentTurn = other player's userId
     - If timed mode: state.turnTimer = Date.now()
     - Broadcast OpCode.GAME_STATE { board, currentTurn, moveCount }
```

#### 3.2.7 `matchTerminate`

```
Called on graceful shutdown.

Logic:
  - Broadcast OpCode.SERVER_SHUTDOWN to all players
  - return null
```

#### 3.2.8 `matchSignal`

```
Used for match reservation (matchmaker flow).

Logic:
  - Parse signal data for user reservations
  - Store reservation in state
  - Return state
```

### 3.3 utils.ts — Win Detection

```typescript
// Winning combinations (indices into flat 3x3 board)
const WIN_LINES = [
  [0, 1, 2], [3, 4, 5], [6, 7, 8],  // rows
  [0, 3, 6], [1, 4, 7], [2, 5, 8],  // columns
  [0, 4, 8], [2, 4, 6],             // diagonals
];

function checkWin(board: number[]): { won: boolean; mark: number; line: number[] } | null {
  for (const line of WIN_LINES) {
    const [a, b, c] = line;
    if (board[a] !== 0 && board[a] === board[b] && board[b] === board[c]) {
      return { won: true, mark: board[a], line };
    }
  }
  return null;
}
```

### 3.4 matchmaker.ts — Matchmaker Matched Hook

```
onMatchmakerMatched(ctx, logger, nk, matches):
  - Extract gameMode from matched players' string properties
  - Create an authoritative match:
      matchId = nk.matchCreate('tictactoe', { gameMode })
  - Return matchId
  
  (Nakama will automatically notify matched clients with this matchId)
```

### 3.5 match_rpc.ts — RPC Functions

#### `find_match` RPC

```
Purpose: Client calls this to enter matchmaking queue.

Input (from client): { gameMode: 'classic' | 'timed' }

Logic:
  Option A — Use Nakama Matchmaker:
    - Client calls socket.addMatchmaker() directly (preferred)
    - Server hook onMatchmakerMatched creates the match
  
  Option B — Manual match finding via RPC:
    - List open matches: nk.matchList(limit, true, label_query)
    - If open match found with same gameMode and players < 2:
      → Return { matchId } (client joins directly)
    - Else:
      → Create new match: nk.matchCreate('tictactoe', { gameMode })
      → Return { matchId }
  
  We implement BOTH: matchmaker for random opponents, RPC for browsing.
```

#### `create_private` RPC

```
Purpose: Create a private game room (share match ID with friend).

Input: { gameMode: 'classic' | 'timed' }
Output: { matchId }

Logic:
  - matchId = nk.matchCreate('tictactoe', { gameMode, private: true })
  - Return { matchId }
```

### 3.6 leaderboard.ts — Leaderboard System

#### Setup (in InitModule)

```typescript
// Create leaderboards if they don't exist
nk.leaderboardCreate(
  'global_wins',           // id
  false,                   // authoritative only
  nk.SortOrder.DESCENDING, // highest first
  nk.Operator.INCREMENT,   // each win adds to score
);
```

#### Score Submission (called from match handler on game end)

```
submitLeaderboardScores(state, nk):
  If winner !== 'draw':
    winnerId = state.winner
    loserId  = other player
    
    // Increment winner's score
    nk.leaderboardRecordWrite('global_wins', winnerId, winnerUsername, +1)
    
    // Track stats in storage (wins, losses, streak)
    winnerStats = nk.storageRead([{ collection: 'stats', key: 'record', userId: winnerId }])
    Update: wins++, currentStreak++, bestStreak = max(currentStreak, bestStreak)
    nk.storageWrite([{ collection: 'stats', key: 'record', userId: winnerId, value: updated }])
    
    loserStats = similar read
    Update: losses++, currentStreak = 0
    nk.storageWrite(...)
  
  Else (draw):
    // Update draw count for both, reset streaks
    for each player:
      stats.draws++
      stats.currentStreak = 0
      nk.storageWrite(...)
```

#### `get_leaderboard` RPC

```
Input: { limit: 20, cursor?: string }
Output: { records: [...], nextCursor }

Logic:
  records = nk.leaderboardRecordsList('global_wins', ownerId[], limit, cursor)
  
  For each record, also fetch their stats from storage:
    stats = nk.storageRead(...)
  
  Return enriched records with: rank, username, score, wins, losses, bestStreak
```

---

## 4. Flutter Client — Screens & Navigation

### 4.1 Navigation Flow

```
App Launch
    │
    ▼
┌──────────────┐     No session      ┌───────────────────┐
│ Splash Screen │ ──────────────────► │  Nickname Screen   │
│ (auto-auth)   │                     │  "Who are you?"    │
└──────┬───────┘                     │  [Nickname input]  │
       │ Has session                  │  [Continue]        │
       ▼                              └────────┬──────────┘
┌──────────────────────┐                       │
│     Home Screen       │ ◄────────────────────┘
│                        │
│  [Play Classic]        │──────┐
│  [Play Timed]          │──────┤
│  [Play with Friend]   │──┐   │
│  [Leaderboard]         │  │   │
└────────────────────────┘  │   │
                            │   │
      ┌─────────────────────┘   │
      │                         ▼
      │              ┌──────────────────┐
      │              │ Matchmaking      │
      │              │ "Finding a       │
      │              │  random player..."│
      │              │ [Cancel]          │
      │              └────────┬─────────┘
      │                       │ Matched
      │    ┌──────────────────┘
      ▼    ▼
┌──────────────────────┐
│    Game Screen         │
│                        │
│  [Player Info Bar]     │
│  [Timer (if timed)]    │
│  [3×3 Board]           │
│  [Status Text]         │
└────────┬───────────────┘
         │ Game Over
         ▼
┌──────────────────────┐
│   Result Screen        │
│                        │
│  "WINNER! +200 pts"   │
│  [Mini Leaderboard]   │
│  [Play Again]          │
│  [Home]                │
└────────────────────────┘

┌──────────────────────┐
│  Leaderboard Screen    │
│                        │
│  [Rank | Name | W/L   │
│   | Streak | Score]    │
│  [Scrollable list]     │
│  [Back]                │
└────────────────────────┘
```

### 4.2 Screen Details

> **Responsive Layout Strategy (all screens)**:  
> Every screen is wrapped in a `ResponsiveLayout` widget that constrains content
> to `maxWidth: 480px` and centers it horizontally. This ensures the game looks like
> a mobile app even on a wide desktop browser. On actual mobile devices, it uses
> full width. The board itself is always rendered as a square using `AspectRatio(1)`.

```dart
// widgets/responsive_layout.dart (simplified)
class ResponsiveLayout extends StatelessWidget {
  final Widget child;
  const ResponsiveLayout({required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: child,
      ),
    );
  }
}
```

#### Splash Screen
- Auto-authenticates using device ID (`getNakamaClient().authenticateDevice(deviceId)`)
- Device ID generated via `platform_utils.dart` (UUID on all platforms, stored in SharedPreferences)
- Checks for stored session token in SharedPreferences, refreshes if valid
- If first time → navigate to Nickname Screen
- If returning user → navigate to Home Screen
- Shows app logo + loading animation
- **Web**: loads near-instantly; **Mobile**: briefly shows while auth completes

#### Nickname Screen
- Text field for nickname input (3-16 characters, alphanumeric)
- "Continue" button
- Calls `getNakamaClient().updateAccount(username: nickname)` after auth
- Navigates to Home Screen
- **Web**: text field auto-focuses, Enter key submits (keyboard listener)
- **Mobile**: keyboard slides up, content scrolls to stay visible

#### Home Screen
- Welcome message: "Hello, {username}!"
- Three play buttons:
  - **Play Classic** → enters matchmaker with `gameMode: 'classic'`
  - **Play Timed (30s)** → enters matchmaker with `gameMode: 'timed'`
  - **Play with Friend** → creates private match, shows match ID to share
    - **Web bonus**: "Copy Link" button that copies `play.yourdomain.com/join?match=<id>` to clipboard
    - **Mobile**: share match ID via system share sheet (Share plugin) or clipboard
- **Leaderboard** button → navigates to Leaderboard Screen
- Player's own stats shown (W/L/Streak) fetched from storage

#### Matchmaking Screen
- "Finding a random player..." with animated spinner
- "It usually takes 25 seconds." helper text
- **Cancel** button → removes matchmaker ticket
- On match found → auto-navigate to Game Screen
- Uses `socket.addMatchmaker(minCount: 2, maxCount: 2, query: '*', stringProperties: { gameMode })`
- Listens to `socket.onMatchmakerMatched` → joins the match
- **Web**: browser tab title changes to "Searching..." for background tab awareness

#### Game Screen
- **Player Info Bar** (top): Shows both player names + marks (X/O), highlights whose turn
- **Timer** (timed mode only): Countdown bar/circle, updates from server broadcasts
- **Board**: 3×3 grid, each cell tappable only when it's your turn and cell is empty
  - On tap → `socket.sendMatchData(matchId, OpCode.MAKE_MOVE, { position: index })`
  - Wait for server state update before showing the move (server-authoritative!)
  - **Web**: mouse hover effect on available cells (cursor pointer + subtle highlight)
  - **Mobile**: tap with haptic feedback on cell placement
- **Status Text**: "Your Turn" / "Opponent's Turn" / "You Won!" / "You Lost"
- Listens to `socket.onMatchData`:
  - `OpCode.GAME_STATE` → update board and turn indicator
  - `OpCode.GAME_OVER` → navigate to Result Screen
  - `OpCode.TIMER_UPDATE` → update countdown
  - `OpCode.OPPONENT_LEFT` → show "Opponent disconnected" dialog
  - `OpCode.MOVE_REJECTED` → show error toast
- **Web**: disable browser back button during active game (use `go_router` redirect guard)

#### Result Screen
- Large X or O icon with animation
- "WINNER! +200 pts" or "LOSER" or "DRAW"
- Mini leaderboard showing top 5 + player's own rank
- **Play Again** → re-enters matchmaker with same mode
- **Home** → navigates to Home Screen

#### Leaderboard Screen
- Full scrollable leaderboard
- Each row: Rank, Username, W/L/D, Best Streak, Score
- Highlight current player's row
- Pull-to-refresh (works on all platforms; on web, also a refresh button)
- Fetches via RPC `get_leaderboard`

---

## 5. Feature Breakdown & Implementation Plan

### 5.1 Authentication

**Server Side**: Nakama handles this natively, no custom code needed.

**Client Side**:
```
platform_utils.dart:

  /// Generates or retrieves a persistent device ID across platforms.
  /// This is the KEY cross-platform concern for authentication.
  
  Future<String> getDeviceId():
    - Read stored ID from SharedPreferences ('device_id')
    - If found → return it
    - If not found → generate new UUID:
      
      ON WEB (kIsWeb == true):
        - Generate UUID via Uuid().v4()
        - Store in SharedPreferences (backed by localStorage)
        - This persists across browser sessions (same origin)
        - NOTE: cleared if user clears browser data → treated as new user
      
      ON ANDROID:
        - Option A: Uuid().v4() stored in SharedPreferences (simple, recommended)
        - Option B: android.Settings.Secure.ANDROID_ID (survives reinstalls)
        - We use Option A for simplicity and privacy
      
      ON iOS:
        - Option A: Uuid().v4() stored in SharedPreferences (simple, recommended)
        - Option B: UIDevice.identifierForVendor (resets on reinstall)
        - We use Option A for simplicity

auth_service.dart:

  authenticateDevice():
    - deviceId = await getDeviceId()
    - Call getNakamaClient().authenticateDevice(deviceId: deviceId, create: true)
    - Receive Session object (userId, token, refreshToken)
    - Store tokens in SharedPreferences (works on all platforms)
    - Return session
  
  restoreSession():
    - Read tokens from SharedPreferences
    - Reconstruct session
    - Check if expired → if yes, call sessionRefresh
    - If refresh fails → re-authenticate
  
  updateUsername(String username):
    - Call getNakamaClient().updateAccount(username: username)
  
  logout():
    - Clear SharedPreferences (keep device_id, clear tokens)
    - Close socket
```

### 5.2 Realtime Socket Connection

**Client Side**:
```
nakama_service.dart:

  connectSocket(Session session):
    - NakamaWebsocketClient.init(
        host: AppConfig.nakamaHost,
        ssl: AppConfig.ssl,
        token: session.token,
      )
    
    // NOTE: On ALL platforms (web, Android, iOS), the socket uses WebSocket.
    // The Nakama Dart SDK handles this uniformly — no platform checks needed.
    // On web, it uses the browser's native WebSocket API.
    // On mobile, it uses the dart:io WebSocket.
    
    - Register global listeners:
      - onMatchData       → route to match_provider
      - onMatchPresence   → route to match_provider  
      - onMatchmakerMatched → route to matchmaking_provider
      - onDisconnect      → attempt reconnect with backoff
  
  disconnectSocket():
    - NakamaWebsocketClient.instance.close()

  // WEB-SPECIFIC CONCERN: Browser tab visibility
  // When a browser tab goes to background, the browser may throttle
  // WebSocket keep-alives. Handle reconnection on tab re-focus:
  handleWebVisibility():
    - If kIsWeb:
      - Listen to document.onVisibilityChange
      - When tab becomes visible again:
        - Check if socket is still connected
        - If disconnected → reconnect and re-join match (if in-game)
```

### 5.3 Matchmaking

**Client Side (matchmaking_provider.dart)**:
```
  startMatchmaking(String gameMode):
    - ticket = socket.addMatchmaker(
        minCount: 2,
        maxCount: 2,
        query: '*',
        stringProperties: { 'game_mode': gameMode },
        numericProperties: {},
      )
    - Store ticket reference (for cancellation)
    - Update state to 'searching'
  
  cancelMatchmaking():
    - socket.removeMatchmaker(ticket)
    - Update state to 'idle'
  
  onMatchmakerMatched(MatchmakerMatched matched):
    - matchId = matched.matchId
    - If matchId is null (relayed) → ERROR, should not happen
    - match = socket.joinMatch(matchId)
    - Store match reference
    - Update state to 'matched'
    - Navigate to Game Screen
```

**Server Side (matchmaker.ts)**:
```
  onMatchmakerMatched(ctx, logger, nk, matches):
    - entries = matches  // array of matched users
    - gameMode = entries[0].stringProperties['game_mode'] || 'classic'
    - matchId = nk.matchCreate('tictactoe', { gameMode })
    - return matchId
```

### 5.4 Server-Authoritative Game Logic

Fully covered in Section 3.2 above. Key points:
- Client NEVER directly mutates the board
- Client sends `OpCode.MAKE_MOVE` with position
- Server validates, applies, checks win/draw, broadcasts result
- Client only renders what server tells it

### 5.5 Concurrent Game Support

Nakama handles this natively. Each `nk.matchCreate()` spawns an independent match instance with its own isolated state. Key implementation details:

- Each match has a unique `matchId`
- Match state is isolated in Nakama's in-memory region
- The match handler is stateless between matches — all state is in the `state` object
- Label filtering enables listing/finding specific matches
- No shared mutable state between matches

**No additional code needed** — this is architectural by default with authoritative matches.

### 5.6 Leaderboard System

**Server Side (leaderboard.ts)**:
```
  Setup (in InitModule):
    nk.leaderboardCreate('global_wins', false, SortOrder.DESCENDING, Operator.INCREMENT)
  
  submitScore (called from match handler):
    On win:
      nk.leaderboardRecordWrite('global_wins', winnerId, username, 1)
      
    Player stats (stored in Nakama Storage):
      Collection: 'player_stats'
      Key: 'record'
      Value: { wins, losses, draws, currentStreak, bestStreak, totalGames }
  
  RPC 'get_leaderboard':
    Input:  { limit, cursor }
    Output: {
      records: [{ rank, userId, username, score, stats: { wins, losses, streak } }],
      ownerRecord: { ... },  // caller's own rank
      nextCursor
    }
    
    Logic:
      leaderboardRecords = nk.leaderboardRecordsList('global_wins', [], limit, cursor)
      For each record:
        Fetch storage stats for userId → enrich record
      
      Also fetch caller's own record:
        nk.leaderboardRecordsList('global_wins', [ctx.userId], 1)
      
      Return combined result
```

**Client Side (leaderboard_service.dart)**:
```
  fetchLeaderboard(int limit):
    response = getNakamaClient().rpc(session, 'get_leaderboard', jsonEncode({ limit }))
    Parse response → List<LeaderboardEntry>
  
  fetchPlayerStats():
    response = getNakamaClient().readStorageObjects(session, [
      StorageObjectId(collection: 'player_stats', key: 'record', userId: currentUserId)
    ])
    Parse → PlayerStats
```

### 5.7 Timer-Based Game Mode

**Server Side (integrated into match_handler.ts)**:
```
  In matchInit:
    If gameMode === 'timed':
      state.turnDuration = 30  // seconds
      tickRate = 2             // check timer twice per second
  
  In matchJoin (when game starts):
    If timed:
      state.turnTimer = Date.now()
  
  In matchLoop:
    If timed and phase === 'PLAYING':
      elapsed = (Date.now() - state.turnTimer) / 1000
      remaining = Math.ceil(state.turnDuration - elapsed)
      
      // Broadcast timer update to clients
      dispatcher.broadcastMessage(OpCode.TIMER_UPDATE, 
        JSON.stringify({ remaining, currentTurn: state.currentTurn })
      )
      
      // Check timeout
      If remaining <= 0:
        // Current player loses by timeout
        otherPlayer = getOtherPlayer(state, state.currentTurn)
        state.winner = otherPlayer.userId
        state.phase = 'ENDED'
        dispatcher.broadcastMessage(OpCode.GAME_OVER,
          JSON.stringify({ 
            winner: otherPlayer.userId, 
            reason: 'timeout',
            board: state.board 
          })
        )
        submitLeaderboardScores(state, nk)
  
  In matchLoop (processing MAKE_MOVE):
    After valid move and turn switch:
      state.turnTimer = Date.now()  // reset timer for new turn
```

**Client Side (game_screen.dart)**:
```
  Timer Widget:
    - Receives remaining seconds from OpCode.TIMER_UPDATE
    - Displays circular countdown indicator
    - Changes color: green → yellow → red as time decreases
    - Pulses/flashes below 5 seconds
    
    Implementation:
      AnimatedBuilder with Tween for smooth countdown
      Stack with CircularProgressIndicator.value
      Text showing seconds remaining
```

---

## 6. Data Models & OpCodes

### 6.1 OpCodes (shared between client and server)

```
// Both client/opcodes.dart AND server/types.ts must match!

enum OpCode {
  // Client → Server
  MAKE_MOVE     = 1,    // { position: number }  (0-8)
  REQUEST_REMATCH = 2,  // {} 
  
  // Server → Client
  GAME_START    = 10,   // { board, currentTurn, players, gameMode, turnDuration? }
  GAME_STATE    = 11,   // { board, currentTurn, moveCount }
  GAME_OVER     = 12,   // { winner, reason, board, winningLine?, stats? }
  MOVE_REJECTED = 13,   // { reason: string }
  PLAYER_JOINED = 14,   // { userId, username, mark }
  OPPONENT_LEFT = 15,   // { userId }
  TIMER_UPDATE  = 16,   // { remaining: number, currentTurn }
  SERVER_SHUTDOWN = 17, // {}
}
```

### 6.2 Server Match State (TypeScript)

```typescript
interface MatchState {
  // Board
  board: number[];          // [0,0,0, 0,0,0, 0,0,0] — 0=empty, 1=X, 2=O
  moveCount: number;
  
  // Players
  players: {
    [userId: string]: {
      presence: nkruntime.Presence;
      mark: number;         // 1=X, 2=O
      username: string;
    };
  };
  playerCount: number;
  
  // Game flow
  phase: 'WAITING' | 'PLAYING' | 'ENDED';
  currentTurn: string | null;  // userId
  winner: string | null;       // userId or 'draw'
  winningLine: number[] | null;
  
  // Timer (timed mode)
  gameMode: 'classic' | 'timed';
  turnDuration: number;        // seconds
  turnTimer: number | null;    // Date.now() when turn started
  
  // Disconnect tracking
  disconnectTimers: { [userId: string]: number }; // timestamp of disconnect
}
```

### 6.3 Client Game State (Dart)

```dart
class GameState {
  final List<int> board;           // [0,0,0,...] length 9
  final String? currentTurn;       // userId
  final String? myUserId;
  final int? myMark;               // 1=X, 2=O
  final Map<String, PlayerInfo> players;
  final GamePhase phase;           // waiting, playing, ended
  final String? winnerId;          // userId or 'draw'
  final List<int>? winningLine;
  final String gameMode;           // classic, timed
  final int? timerRemaining;       // seconds left (timed mode)
  
  bool get isMyTurn => currentTurn == myUserId;
  bool get iWon => winnerId == myUserId;
  bool get isDraw => winnerId == 'draw';
}

class PlayerInfo {
  final String userId;
  final String username;
  final int mark;  // 1=X, 2=O
}

enum GamePhase { waiting, playing, ended }
```

### 6.4 Leaderboard Entry (Dart)

```dart
class LeaderboardEntry {
  final int rank;
  final String userId;
  final String username;
  final int score;
  final int wins;
  final int losses;
  final int draws;
  final int bestStreak;
  final bool isCurrentUser;
}
```

---

## 7. Deployment Plan

### 7.1 VPS Requirements

- **OS**: Ubuntu 22.04 LTS or 24.04 LTS
- **RAM**: Minimum 2 GB (4 GB recommended)
- **CPU**: 2 vCPUs
- **Storage**: 20 GB SSD
- **Ports**: 80, 443 (Nginx — serves web app + proxies API), 7351 (Nakama Console, restrict to VPN/IP)
- **DNS**: Two A records — `yourdomain.com` (API) and `play.yourdomain.com` (Flutter web app)

> **Note**: The VPS hosts everything — Nakama server, PostgreSQL, AND the Flutter web
> build. No separate web hosting (Vercel, Netlify, etc.) is needed. Nginx serves the
> Flutter web app as static files and reverse-proxies Nakama API traffic.

### 7.2 Docker Compose Setup

```yaml
# docker-compose.yml

version: '3.8'

services:
  postgres:
    image: postgres:16-alpine
    container_name: ttt_postgres
    restart: always
    environment:
      POSTGRES_USER: nakama
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: nakama
    volumes:
      - pgdata:/var/lib/postgresql/data
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "nakama"]
      interval: 5s
      timeout: 5s
      retries: 5

  nakama:
    image: heroiclabs/nakama:3.24.2
    container_name: ttt_nakama
    restart: always
    depends_on:
      postgres:
        condition: service_healthy
    environment:
      - NAKAMA_SOCKET_SERVER_KEY=${NAKAMA_SERVER_KEY}
      - NAKAMA_SESSION_ENCRYPTION_KEY=${NAKAMA_ENCRYPTION_KEY}
      - NAKAMA_RUNTIME_HTTP_KEY=${NAKAMA_HTTP_KEY}
    entrypoint:
      - "/bin/sh"
      - "-ecx"
      - >
        /nakama/nakama migrate up
        --database.address nakama:${POSTGRES_PASSWORD}@postgres:5432/nakama?sslmode=disable &&
        exec /nakama/nakama
        --config /nakama/data/local.yml
        --database.address nakama:${POSTGRES_PASSWORD}@postgres:5432/nakama?sslmode=disable
        --socket.server_key ${NAKAMA_SERVER_KEY}
        --session.encryption_key ${NAKAMA_ENCRYPTION_KEY}
        --runtime.http_key ${NAKAMA_HTTP_KEY}
        --logger.level INFO
    volumes:
      - ./data:/nakama/data          # local.yml + modules/
    ports:
      - "7349:7349"   # gRPC
      - "7350:7350"   # HTTP API
      - "7351:7351"   # Console
    healthcheck:
      test: ["CMD", "/nakama/nakama", "healthcheck"]
      interval: 10s
      timeout: 5s
      retries: 5

  nginx:
    image: nginx:alpine
    container_name: ttt_nginx
    restart: always
    depends_on:
      - nakama
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/default.conf:/etc/nginx/conf.d/default.conf
      - ./certbot/conf:/etc/letsencrypt
      - ./certbot/www:/var/www/certbot
      - ./web-build:/var/www/ttt:ro   # Flutter web build (read-only)

  certbot:
    image: certbot/certbot
    volumes:
      - ./certbot/conf:/etc/letsencrypt
      - ./certbot/www:/var/www/certbot
    entrypoint: "/bin/sh -c 'trap exit TERM; while :; do certbot renew; sleep 12h; done'"

volumes:
  pgdata:
```

### 7.3 Nginx Configuration (SSL Reverse Proxy + Flutter Web Hosting)

```nginx
# nginx/default.conf

upstream nakama_api {
    server nakama:7350;
}

# --- HTTP → HTTPS redirect + ACME challenge ---
server {
    listen 80;
    server_name yourdomain.com play.yourdomain.com;
    
    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }
    
    location / {
        return 301 https://$host$request_uri;
    }
}

# --- Flutter Web App (play.yourdomain.com) ---
server {
    listen 443 ssl;
    server_name play.yourdomain.com;

    ssl_certificate /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;

    root /var/www/ttt;
    index index.html;

    # Flutter web uses client-side routing — all paths serve index.html
    location / {
        try_files $uri $uri/ /index.html;
    }

    # Cache static assets aggressively
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff2?|ttf)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    # Don't cache index.html or main.dart.js (so updates propagate)
    location = /index.html {
        add_header Cache-Control "no-cache, no-store, must-revalidate";
    }
    location = /main.dart.js {
        add_header Cache-Control "no-cache, no-store, must-revalidate";
    }
}

# --- Nakama API (yourdomain.com) ---
server {
    listen 443 ssl;
    server_name yourdomain.com;

    ssl_certificate /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;

    # CORS headers — required for Flutter web to talk to Nakama API
    # The web app on play.yourdomain.com needs to reach API on yourdomain.com
    set $cors_origin "";
    if ($http_origin ~* "^https://play\.yourdomain\.com$") {
        set $cors_origin $http_origin;
    }

    # WebSocket support (Nakama realtime)
    location /ws {
        proxy_pass http://nakama_api;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_read_timeout 86400;

        # CORS for WebSocket preflight
        add_header Access-Control-Allow-Origin $cors_origin always;
        add_header Access-Control-Allow-Credentials true always;
    }

    # HTTP API (REST + gRPC-web)
    location / {
        proxy_pass http://nakama_api;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        # CORS headers for web client
        add_header Access-Control-Allow-Origin $cors_origin always;
        add_header Access-Control-Allow-Methods "GET, POST, PUT, DELETE, OPTIONS" always;
        add_header Access-Control-Allow-Headers "Authorization, Content-Type, Accept" always;
        add_header Access-Control-Allow-Credentials true always;

        # Handle preflight OPTIONS requests
        if ($request_method = OPTIONS) {
            add_header Access-Control-Allow-Origin $cors_origin;
            add_header Access-Control-Allow-Methods "GET, POST, PUT, DELETE, OPTIONS";
            add_header Access-Control-Allow-Headers "Authorization, Content-Type, Accept";
            add_header Access-Control-Max-Age 86400;
            add_header Content-Length 0;
            return 204;
        }
    }
}
```

> **CORS Explained**: When the Flutter web app runs on `play.yourdomain.com` and makes
> API calls to `yourdomain.com`, the browser enforces same-origin policy. The CORS
> headers above tell the browser these cross-origin requests are allowed. This is NOT
> needed for Android/iOS — only browsers enforce CORS.
>
> **Alternative**: If you prefer to avoid CORS entirely, serve both the web app AND the
> Nakama API from the same domain (e.g., `yourdomain.com/` for web app, `yourdomain.com/api/`
> proxied to Nakama). This requires adjusting the Nakama base path in the Flutter client.

### 7.4 Nakama Server Config

```yaml
# data/local.yml

name: tictactoe-prod
data_dir: "./data/"

logger:
  stdout: true
  level: "info"
  format: "json"

console:
  port: 7351
  username: "admin"
  password: "${CONSOLE_PASSWORD}"  # Change this!

runtime:
  js_entrypoint: "build/index.js"
  
matchmaker:
  interval_sec: 5      # Check matchmaker every 5 seconds
  max_intervals: 6     # Allow up to 30 seconds before relaxed matching
  rev_precision: true   # Bidirectional matching
```

### 7.5 Deployment Steps

```
1. PROVISION VPS
   - Launch Ubuntu 22.04/24.04 VPS (minimum 2GB RAM, 2 vCPU)
   - SSH in, update packages: sudo apt update && sudo apt upgrade -y
   - Install Docker & Docker Compose
   - Point domain DNS:
       A record:  yourdomain.com      → VPS IP
       A record:  play.yourdomain.com → VPS IP  (for Flutter web)

2. CLONE REPO
   git clone <your-repo> /app/tictactoe
   cd /app/tictactoe

3. CONFIGURE
   - Copy .env.example to .env
   - Generate random keys for:
     POSTGRES_PASSWORD, NAKAMA_SERVER_KEY, NAKAMA_ENCRYPTION_KEY, NAKAMA_HTTP_KEY
   - Update nginx/default.conf with your actual domain names

4. BUILD SERVER RUNTIME
   cd server/
   npm install
   npm run build         # Compiles TypeScript → build/index.js
   cp build/index.js ../data/modules/index.js
   cd ..

5. BUILD FLUTTER WEB APP
   cd client/
   # Update app_config.dart with production server URL:
   #   nakamaHost: 'yourdomain.com'
   #   ssl: true
   flutter build web --release --web-renderer canvaskit
   # Copy output to web-build directory served by Nginx:
   cp -r build/web/* ../web-build/
   cd ..

6. OBTAIN SSL CERTIFICATE
   # First start nginx without SSL for ACME challenge:
   # (temporarily comment out the 443 server blocks in nginx config)
   docker compose up -d nginx
   docker compose run certbot certonly --webroot \
     -w /var/www/certbot \
     -d yourdomain.com -d play.yourdomain.com
   # Uncomment the 443 blocks, then restart:
   docker compose restart nginx

7. START ALL SERVICES
   docker compose up -d

8. VERIFY DEPLOYMENT
   - https://play.yourdomain.com      → Flutter web app loads
   - https://yourdomain.com/healthcheck → Nakama API responds
   - https://yourdomain.com:7351       → Nakama Console (or restrict to VPN)
   - Open web app in two browser tabs, play a match against yourself
   - Check logs: docker compose logs -f nakama

9. BUILD & DISTRIBUTE MOBILE APPS
   cd client/

   # ---- ANDROID ----
   # Update app_config.dart (same production URL as web)
   flutter build apk --release
   # Output: build/app/outputs/flutter-apk/app-release.apk
   # OR for Play Store:
   flutter build appbundle --release
   # Output: build/app/outputs/bundle/release/app-release.aab

   # ---- iOS ----
   # Requires macOS with Xcode installed
   # Configure signing in ios/Runner.xcworkspace:
   #   - Set Bundle Identifier (e.g., com.yourcompany.tictactoe)
   #   - Select your Development Team
   #   - Configure provisioning profiles
   flutter build ios --release
   # Then archive and upload via Xcode:
   #   Product → Archive → Distribute App → TestFlight / App Store

10. SHARE DELIVERABLES
    - Web game URL:     https://play.yourdomain.com
    - Android APK:      Upload to GitHub Releases or share directly
    - iOS:              Share via TestFlight invite link
    - Nakama endpoint:  https://yourdomain.com
    - Source code repo:  GitHub/GitLab link
```

### 7.6 Multi-Platform app_config.dart

```dart
// lib/config/app_config.dart

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

class AppConfig {
  // In production, all platforms connect to the same server.
  // In development, web uses localhost differently than mobile emulators.
  
  static String get nakamaHost {
    if (kReleaseMode) {
      return 'yourdomain.com';
    }
    // Development:
    if (kIsWeb) {
      return '127.0.0.1';       // Browser can reach localhost directly
    }
    return '10.0.2.2';          // Android emulator → host machine
    // For iOS simulator, use '127.0.0.1' or your machine's LAN IP
  }

  static bool get ssl => kReleaseMode;  // SSL in prod, plain in dev

  static String get serverKey => 'defaultkey';  // Change for production!

  static int get httpPort => kReleaseMode ? 443 : 7350;
  static int get grpcPort => 7349;  // Only used on mobile (not web)
}
```

### 7.7 Environment Variables (.env)

```
POSTGRES_PASSWORD=<generate-random-32-char>
NAKAMA_SERVER_KEY=<generate-random-32-char>
NAKAMA_ENCRYPTION_KEY=<generate-random-32-char>
NAKAMA_HTTP_KEY=<generate-random-32-char>
CONSOLE_PASSWORD=<strong-admin-password>
DOMAIN=yourdomain.com
WEB_DOMAIN=play.yourdomain.com
```

---

## 8. Testing Strategy

### 8.1 Server Testing

- **Unit test win detection**: Test all 8 winning lines, draws, incomplete games
- **Match handler simulation**: Mock `nk`, `dispatcher`, test move validation:
  - Move on wrong turn → rejected
  - Move on occupied cell → rejected
  - Move out of bounds → rejected
  - Valid move → state updated
  - Winning move → game ends correctly
  - 9th move draw → game ends as draw
  - Timer timeout → correct player forfeits
- **Leaderboard**: Test score increments, stats updates, streak tracking

### 8.2 Client Testing

- **Widget tests**: Board renders correctly, cells respond to taps, timer displays
- **Integration tests**: Full auth → matchmake → play → result flow
- **Provider tests**: State transitions mirror server messages

### 8.3 Multiplayer Testing (Manual)

```
How to test multiplayer:

1. Start the server locally: docker compose up -d
2. Open TWO clients — mix and match platforms freely:
   - Two browser tabs (flutter run -d chrome + another tab at localhost)
   - Browser tab + Android emulator
   - Browser tab + iOS simulator
   - Two physical phones on same network
   - One phone + one browser on desktop
   
   All platforms connect to the same Nakama server and can play against
   each other (web player vs mobile player works seamlessly).

3. Both sign in (auto device auth gives different IDs per client)
4. Both tap "Play Classic"
5. Verify:
   a. Both enter matchmaking
   b. Within a few seconds, both land on the game screen
   c. Player X sees "Your Turn", Player O sees "Opponent's Turn"
   d. X taps a cell → both boards update
   e. Continue until win/draw
   f. Result screen shows correct outcome for both
   g. Leaderboard updates with new score

6. Timed mode test:
   a. Both tap "Play Timed"
   b. Verify countdown timer appears
   c. Let timer run out → verify automatic forfeit
   
7. Disconnect test:
   a. During a game, kill one app / close one browser tab
   b. Verify other player sees "Opponent disconnected"
   c. After grace period, remaining player wins by forfeit

8. Cross-platform test:
   a. Player A on Chrome desktop, Player B on Android phone
   b. Verify full game flow works identically
   c. Check UI scaling on both (responsive layout)

9. Web-specific checks:
   a. Test in Chrome, Firefox, Safari, Edge
   b. Verify WebSocket connection stays alive (no browser-specific drops)
   c. Test browser tab going to background → reconnect on focus
   d. Test page refresh during game → should re-authenticate and show home
   e. Test mobile browser (phone's Chrome) — responsive UI works
```

---

## 9. Implementation Phases & Timeline

### Phase 1: Foundation (Days 1-2)

```
Outputs: Auth working on web + mobile, socket connecting, basic project structure

Server:
  ☐ Set up nakama-project-template with TypeScript
  ☐ Configure tsconfig.json and rollup.config.js
  ☐ Write main.ts with InitModule skeleton
  ☐ Docker Compose running locally (Nakama + Postgres)
  ☐ Verify server starts and console accessible

Client:
  ☐ Flutter project created with dependencies
  ☐ Enable web: flutter create . (if not already web-enabled)
  ☐ Verify builds on all three platforms:
    ☐ flutter run -d chrome          (web)
    ☐ flutter run -d <emulator>      (android)
    ☐ flutter run -d <simulator>     (ios, if macOS available)
  ☐ platform_utils.dart — cross-platform device ID generation
  ☐ app_config.dart — platform-aware server host config (kIsWeb checks)
  ☐ nakama_service.dart — client + socket initialization
  ☐ auth_service.dart — device authentication (works on all platforms)
  ☐ responsive_layout.dart — constrained max-width wrapper for web
  ☐ Splash screen → auto auth → Home screen
  ☐ Nickname screen → update username
  ☐ Home screen (static, buttons don't work yet)
```

### Phase 2: Core Game Loop (Days 3-5)

```
Outputs: Two players can play a full game of tic-tac-toe

Server:
  ☐ match_handler.ts — matchInit, matchJoinAttempt, matchJoin
  ☐ match_handler.ts — matchLoop with MAKE_MOVE processing
  ☐ utils.ts — checkWin function
  ☐ match_rpc.ts — find_match RPC (manual match finding)
  ☐ matchmaker.ts — onMatchmakerMatched hook
  ☐ All OpCodes defined in types.ts

Client:
  ☐ opcodes.dart — mirror server OpCodes
  ☐ game_state.dart model
  ☐ match_provider.dart — manages game state from server messages
  ☐ matchmaking_provider.dart — matchmaker flow
  ☐ Matchmaking screen — spinner + cancel
  ☐ Game screen:
    ☐ board_widget.dart — 3×3 grid
    ☐ cell_widget.dart — X/O rendering
    ☐ player_info_bar.dart — shows both players
    ☐ Tap to send move, render server state updates
  ☐ Result screen — basic win/lose/draw display
```

### Phase 3: Leaderboard (Days 6-7)

```
Outputs: Scores tracked, leaderboard viewable

Server:
  ☐ leaderboard.ts — create leaderboard in InitModule
  ☐ Score submission on game end (integrated in match handler)
  ☐ Player stats in storage (wins, losses, streak)
  ☐ get_leaderboard RPC

Client:
  ☐ leaderboard_service.dart — fetch leaderboard + stats
  ☐ leaderboard_provider.dart — state management
  ☐ Leaderboard screen — full list with rank, stats
  ☐ Result screen — add mini leaderboard
  ☐ Home screen — show player's own stats
```

### Phase 4: Timer Mode (Days 8-9)

```
Outputs: Timed games work with countdown and auto-forfeit

Server:
  ☐ Timer logic in matchInit (set tickRate, turnDuration)
  ☐ Timer check in matchLoop (timeout detection)
  ☐ Timer reset on turn switch
  ☐ OpCode.TIMER_UPDATE broadcast
  ☐ Matchmaker string property for game mode filtering

Client:
  ☐ timer_widget.dart — animated countdown
  ☐ Game screen — integrate timer above board
  ☐ Home screen — separate "Play Timed" button
  ☐ Matchmaking — pass gameMode to matchmaker
  ☐ Handle OpCode.TIMER_UPDATE in match_provider
```

### Phase 5: Polish, Responsive UI & Edge Cases (Days 10-11)

```
Outputs: Robust handling of all edge cases, responsive UI on all platforms

Server:
  ☐ Disconnect grace period in matchLeave + matchLoop
  ☐ matchTerminate for graceful shutdown
  ☐ Private match creation (create_private RPC)

Client — Cross-Platform UI:
  ☐ responsive_layout.dart:
    - Wrap all screens in a ConstrainedBox(maxWidth: 480)
    - Center content horizontally on wide screens (web desktop)
    - On mobile browsers, use full width
    - Use LayoutBuilder to adapt padding/margins
  ☐ Web-specific:
    - Configure web/index.html: title, favicon, meta viewport
    - Set up manifest.json for PWA (installable from browser)
    - Use CanvasKit renderer for consistent cross-browser rendering
    - Handle browser back button via go_router
    - Remove URL hash (#) using url_strategy package
    - Test keyboard/mouse interactions (hover states on cells)
  ☐ Mobile-specific:
    - Haptic feedback on cell tap (HapticFeedback.lightImpact)
    - Handle app lifecycle (pause/resume) → reconnect socket
    - Respect safe areas (notch, bottom bar)

Client — General Polish:
  ☐ Disconnect handling — show dialog, reconnect attempt
  ☐ Error handling — network failures, timeouts
  ☐ Session refresh logic
  ☐ Animations:
    ☐ X/O placement animation (scale + fade in)
    ☐ Winning line highlight animation
    ☐ Matchmaking spinner
  ☐ Sound effects (optional): move placed, win, lose
  ☐ Private match flow — create + share match ID + join
  ☐ "Play Again" → re-matchmake with same mode
```

### Phase 6: Deployment — All Platforms (Days 12-14)

```
Outputs: Live on VPS, web playable publicly, mobile APK/IPA ready

Server Deployment:
  ☐ Provision VPS (e.g., Hetzner, Linode, DigitalOcean)
  ☐ Install Docker + Docker Compose
  ☐ Domain setup + DNS (yourdomain.com + play.yourdomain.com)
  ☐ SSL certificate via Certbot (both domains)
  ☐ Deploy Nakama + Postgres + Nginx
  ☐ Build server runtime and copy to data/modules

Web Deployment:
  ☐ Update app_config.dart with production URLs
  ☐ flutter build web --release --web-renderer canvaskit
  ☐ Copy build/web/* to VPS web-build/ directory
  ☐ Verify: https://play.yourdomain.com loads and works
  ☐ Test in Chrome, Firefox, Safari, Edge
  ☐ Test on mobile browsers (phone Chrome/Safari)
  ☐ Test two browser tabs playing against each other

Android Deployment:
  ☐ flutter build apk --release
  ☐ Test APK on physical device
  ☐ Upload to GitHub Releases (for sharing with LILA team)
  ☐ (Optional) Upload to Play Store via flutter build appbundle

iOS Deployment:
  ☐ Requires macOS + Xcode + Apple Developer account
  ☐ Configure signing (Bundle ID, Team, Provisioning Profile)
  ☐ flutter build ios --release
  ☐ Archive in Xcode → Upload to TestFlight
  ☐ Share TestFlight invite link
  ☐ (If no macOS available: note in README, provide web + Android)

Cross-Platform Verification:
  ☐ Web player vs Android player → full match works
  ☐ Web player vs iOS player → full match works
  ☐ Android player vs iOS player → full match works
  ☐ Leaderboard shows all players regardless of platform

Documentation:
  ☐ Write README with all deliverable links
  ☐ Architecture & design decisions documented
  ☐ Deployment process documented
  ☐ How to test multiplayer (all platforms)
```

---

## 10. README Template

```markdown
# Multiplayer Tic-Tac-Toe

A real-time multiplayer Tic-Tac-Toe game with server-authoritative architecture.

**Tech Stack**: Flutter (Dart) + Nakama (TypeScript Runtime) + PostgreSQL  
**Platforms**: Web, Android, iOS — single codebase

## Live Demo & Downloads
- **Play on Web**: [https://play.yourdomain.com](https://play.yourdomain.com)
- **Android APK**: Download from [GitHub Releases](link)
- **iOS TestFlight**: [TestFlight invite link](link)
- **Nakama Server**: `https://yourdomain.com`
- **Nakama Console**: `https://yourdomain.com:7351` (admin access only)

> All platforms connect to the same server. A web player can matchmake
> against a mobile player seamlessly.

## Features
- Real-time multiplayer via WebSocket (cross-platform: web ↔ mobile)
- Server-authoritative game logic (anti-cheat)
- Automatic matchmaking
- Private game rooms (play with friends)
- Global leaderboard with win/loss/streak tracking
- Timed game mode (30s per turn)
- Handles disconnections gracefully
- Concurrent game support (unlimited simultaneous matches)
- Responsive UI — works on desktop browsers, mobile browsers, and native apps
- PWA support — installable from the browser on mobile

## Architecture
[Describe the server-authoritative pattern, why each decision was made]

### Why Server-Authoritative?
The server validates every move before applying it. Clients cannot manipulate
the game state. This prevents cheating and ensures fair play.

### Communication Protocol
- OpCode-based binary messages over WebSocket
- Server broadcasts validated state to all clients
- No client-side game logic — UI only

### Multi-Platform Strategy
- Single Flutter codebase for Web, Android, and iOS
- Nakama Dart SDK uses REST on web, gRPC on mobile (automatic, no conditional code)
- WebSocket transport for realtime on all platforms
- Responsive layout with max-width constraint for desktop browsers
- Device auth with platform-appropriate ID generation

## Setup & Installation

### Prerequisites
- Docker & Docker Compose
- Flutter SDK (3.19+)
- Node.js (18+) — for building server runtime
- A domain name with two A records (API + web app)
- (For iOS builds) macOS with Xcode + Apple Developer account

### Local Development

1. Clone the repo:
   git clone <repo-url>
   cd tictactoe

2. Start server:
   cd server && npm install && npm run build
   cp build/index.js ../data/modules/
   cd .. && docker compose up -d

3. Run Flutter app (any platform):
   cd client
   flutter run -d chrome      # Web
   flutter run -d <emulator>  # Android
   flutter run -d <simulator> # iOS

### Production Deployment
[Step-by-step VPS deployment guide — see Section 7.5 above]

## API / Server Configuration
- Nakama HTTP API: port 7350 (proxied via Nginx on 443)
- Nakama gRPC: port 7349
- Nakama Console: port 7351
- PostgreSQL: port 5432 (internal only)
- Flutter Web App: served by Nginx on play.yourdomain.com

### Custom RPCs
| RPC ID           | Purpose                        | Input                      |
|------------------|--------------------------------|----------------------------|
| find_match       | Find or create a match         | { gameMode }               |
| create_private   | Create private room            | { gameMode }               |
| get_leaderboard  | Fetch global leaderboard       | { limit, cursor? }         |

## Testing Multiplayer

The easiest way to test: open https://play.yourdomain.com in two browser tabs.
Both will auto-authenticate as different users. Click "Play Classic" in both
tabs and a match will start within seconds.

For cross-platform testing, open the web app in a browser AND run the Android
APK on a phone (same network not required — both connect to the cloud server).

[See full test guide in implementation docs]
```

---

## Appendix A: Key Nakama Dart SDK Methods

```dart
// Authentication
getNakamaClient().authenticateDevice(deviceId: id, create: true)
getNakamaClient().updateAccount(username: name)

// Socket
NakamaWebsocketClient.init(host: h, ssl: true, token: t)
socket.addMatchmaker(minCount: 2, maxCount: 2, query: '*', stringProperties: {})
socket.removeMatchmaker(ticket)
socket.joinMatch(matchId)
socket.leaveMatch(matchId)
socket.sendMatchData(matchId: id, opCode: Int64(code), data: utf8bytes)

// Listeners
socket.onMatchData.listen((MatchData data) { ... })
socket.onMatchPresence.listen((MatchPresenceEvent e) { ... })
socket.onMatchmakerMatched.listen((MatchmakerMatched m) { ... })

// RPC
getNakamaClient().rpc(session: s, id: 'find_match', payload: '{}')

// Storage
getNakamaClient().readStorageObjects(session, [StorageObjectId(...)])

// Leaderboard (via RPC, not direct SDK call)
getNakamaClient().rpc(session: s, id: 'get_leaderboard', payload: '{"limit":20}')
```

## Appendix B: Key Nakama TypeScript Runtime Methods

```typescript
// Match
nk.matchCreate('tictactoe', params)
dispatcher.broadcastMessage(opCode, data, presences?, sender?)
dispatcher.matchKick(presences)
nk.matchList(limit, authoritative, label, minSize, maxSize, query)

// Leaderboard
nk.leaderboardCreate(id, authoritative, sortOrder, operator)
nk.leaderboardRecordWrite(id, ownerId, username, score, subscore?, metadata?)
nk.leaderboardRecordsList(id, ownerIds, limit, cursor?)

// Storage
nk.storageRead([{ collection, key, userId }])
nk.storageWrite([{ collection, key, userId, value, permissionRead, permissionWrite }])

// Matchmaker
initializer.registerMatchmakerMatched(callback)
```

## Appendix C: Sequence Diagrams

### C.1 Matchmaking → Game → Result

```
Player A (Client)          Nakama Server              Player B (Client)
     │                          │                          │
     │── addMatchmaker() ──────►│                          │
     │                          │◄──── addMatchmaker() ────│
     │                          │                          │
     │                    [Matchmaker finds pair]           │
     │                    [onMatchmakerMatched hook]        │
     │                    [nk.matchCreate('tictactoe')]     │
     │                          │                          │
     │◄─ onMatchmakerMatched ──│──► onMatchmakerMatched ──►│
     │     (matchId)            │        (matchId)          │
     │                          │                          │
     │── joinMatch(matchId) ───►│◄── joinMatch(matchId) ───│
     │                          │                          │
     │                    [matchJoin: assign X, O]          │
     │                    [phase = PLAYING]                 │
     │                          │                          │
     │◄── GAME_START ──────────│──────── GAME_START ──────►│
     │  { board, players,       │                          │
     │    currentTurn: A }      │                          │
     │                          │                          │
     │── MAKE_MOVE {pos: 4} ──►│                          │
     │                    [validate: A's turn ✓]           │
     │                    [cell empty ✓]                    │
     │                    [apply: board[4] = 1]            │
     │                    [check win: no]                   │
     │                    [switch turn to B]                │
     │                          │                          │
     │◄── GAME_STATE ──────────│──────── GAME_STATE ──────►│
     │  { board, turn: B }      │                          │
     │                          │                          │
     │                          │◄── MAKE_MOVE {pos: 0} ───│
     │                    [validate: B's turn ✓]           │
     │                    [apply: board[0] = 2]            │
     │                          │                          │
     │◄── GAME_STATE ──────────│──────── GAME_STATE ──────►│
     │                          │                          │
     │         ... (moves continue) ...                    │
     │                          │                          │
     │── MAKE_MOVE {pos: 8} ──►│                          │
     │                    [apply: board[8] = 1]            │
     │                    [checkWin: YES! line [2,4,8]]    │
     │                    [phase = ENDED, winner = A]       │
     │                    [submitLeaderboardScores()]       │
     │                          │                          │
     │◄── GAME_OVER ───────────│──────── GAME_OVER ───────►│
     │  { winner: A,            │     { winner: A,          │
     │    reason: 'win',        │       reason: 'win',      │
     │    winningLine: [2,4,8]} │       winningLine: [2,4,8]}│
     │                          │                          │
```

### C.2 Timer Timeout Flow

```
Player A (Client)          Nakama Server              Player B (Client)
     │                          │                          │
     │   [It's A's turn]        │                          │
     │                          │                          │
     │◄── TIMER_UPDATE ────────│──────── TIMER_UPDATE ────►│
     │   { remaining: 29 }      │                          │
     │                          │                          │
     │◄── TIMER_UPDATE ────────│──────── TIMER_UPDATE ────►│
     │   { remaining: 28 }      │                          │
     │                          │                          │
     │         ... (A doesn't make a move) ...             │
     │                          │                          │
     │◄── TIMER_UPDATE ────────│──────── TIMER_UPDATE ────►│
     │   { remaining: 1 }       │                          │
     │                          │                          │
     │                    [matchLoop: remaining <= 0]       │
     │                    [A forfeits, B wins]              │
     │                    [submitLeaderboardScores()]       │
     │                          │                          │
     │◄── GAME_OVER ───────────│──────── GAME_OVER ───────►│
     │  { winner: B,            │                          │
     │    reason: 'timeout' }   │                          │
```

---

## Appendix D: Cross-Platform Reference (Web / Android / iOS)

### D.1 Platform Behavior Matrix

| Concern | Web (Browser) | Android | iOS |
|---|---|---|---|
| **Nakama transport** | REST/HTTP (auto) | gRPC (auto) | gRPC (auto) |
| **Realtime socket** | Browser WebSocket | dart:io WebSocket | dart:io WebSocket |
| **Device ID storage** | localStorage | SharedPreferences (XML) | NSUserDefaults |
| **Session tokens** | localStorage | SharedPreferences | NSUserDefaults |
| **Sound effects** | HTML5 Audio | native | native |
| **Deep linking** | URL path routing | Intent filters | Universal Links |
| **App lifecycle** | Page visibility API | onPause/onResume | viewDidDisappear |
| **Haptic feedback** | Not available | HapticFeedback | HapticFeedback |
| **Share match ID** | Clipboard + URL copy | System share sheet | System share sheet |
| **Build output** | Static files (JS/HTML) | APK / AAB | IPA (via Xcode) |
| **Distribution** | VPS Nginx hosting | APK link / Play Store | TestFlight / App Store |
| **CORS** | Required (Nginx config) | Not applicable | Not applicable |

### D.2 Web-Specific Implementation Notes

#### Flutter Web Renderer Choice
```bash
# Use CanvasKit for consistent rendering across browsers (recommended for games)
flutter build web --release --web-renderer canvaskit

# CanvasKit: ~2MB download, pixel-perfect rendering, consistent fonts
# HTML renderer: smaller size but inconsistent rendering — avoid for this game
```

#### URL Strategy (Remove `#` from URLs)
```dart
// main.dart
import 'package:url_strategy/url_strategy.dart';

void main() {
  setPathUrlStrategy();  // Changes /#/home to /home (web only, no-op on mobile)
  runApp(const MyApp());
}
```

#### Web-Specific Meta Tags (web/index.html)
```html
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0,
        maximum-scale=1.0, user-scalable=no">
  <!-- Prevent pull-to-refresh on mobile browsers -->
  <style>
    html { overscroll-behavior: none; }
    body { overflow: hidden; margin: 0; padding: 0; }
  </style>
  <!-- PWA Support -->
  <link rel="manifest" href="manifest.json">
  <meta name="apple-mobile-web-app-capable" content="yes">
  <meta name="theme-color" content="#1a1a2e">
</head>
```

#### PWA Manifest (web/manifest.json)
```json
{
  "name": "Tic-Tac-Toe Multiplayer",
  "short_name": "TicTacToe",
  "start_url": "/",
  "display": "standalone",
  "background_color": "#1a1a2e",
  "theme_color": "#1a1a2e",
  "orientation": "portrait",
  "icons": [
    { "src": "icons/icon-192.png", "sizes": "192x192", "type": "image/png" },
    { "src": "icons/icon-512.png", "sizes": "512x512", "type": "image/png" }
  ]
}
```

> With this manifest, mobile browser users can "Add to Home Screen" and the game
> launches in a standalone window without the browser chrome — feels like a native app.

#### Browser Tab Visibility Handling
```dart
// In nakama_service.dart (web only)
import 'dart:html' as html; // Conditional import
import 'package:flutter/foundation.dart' show kIsWeb;

void setupWebVisibilityListener() {
  if (!kIsWeb) return;
  html.document.onVisibilityChange.listen((_) {
    if (html.document.visibilityState == 'visible') {
      // Tab became visible — check socket health, reconnect if needed
      _ensureSocketConnected();
    }
  });
}
```

> **Important**: Use conditional imports for `dart:html` since it's not available on
> mobile. Pattern:
> ```dart
> // platform_web.dart → import 'dart:html';
> // platform_mobile.dart → stub implementation
> // platform_utils.dart → export via conditional import
> ```

#### Keyboard / Mouse Input on Web
```dart
// In board_widget.dart — add hover effect for web
MouseRegion(
  cursor: isMyTurn && cellEmpty 
    ? SystemMouseCursors.click 
    : SystemMouseCursors.basic,
  onEnter: (_) => setState(() => _hovered = true),
  onExit: (_) => setState(() => _hovered = false),
  child: GestureDetector(
    onTap: () => onCellTap(index),
    child: AnimatedContainer(
      duration: Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: _hovered && isMyTurn && cellEmpty
          ? Colors.white.withOpacity(0.05)
          : Colors.transparent,
      ),
      child: cellContent,
    ),
  ),
)
```

### D.3 Android-Specific Notes

#### Minimum SDK & Permissions
```xml
<!-- android/app/src/main/AndroidManifest.xml -->
<uses-permission android:name="android.permission.INTERNET" />

<!-- android/app/build.gradle -->
android {
    defaultConfig {
        minSdkVersion 21        // Flutter default, supports 98%+ of devices
        targetSdkVersion 34     // Latest stable target
    }
}
```

#### App Signing for Release
```bash
# Generate keystore (one-time)
keytool -genkey -v -keystore ~/tictactoe-key.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias tictactoe

# Configure in android/key.properties (DO NOT commit to git)
storePassword=<password>
keyPassword=<password>
keyAlias=tictactoe
storeFile=/path/to/tictactoe-key.jks
```

#### Build Commands
```bash
# Debug APK (for testing)
flutter build apk --debug

# Release APK (for direct distribution / sharing with LILA team)
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk

# App Bundle (for Google Play Store)
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

### D.4 iOS-Specific Notes

#### Requirements
- macOS machine with Xcode 15+ installed
- Apple Developer account ($99/year) for TestFlight/App Store distribution
- If no macOS available: note in deliverables, provide web URL + Android APK

#### Configuration
```
ios/Runner.xcworkspace:
  1. Open in Xcode
  2. Select Runner target → Signing & Capabilities
  3. Set Bundle Identifier: com.yourcompany.tictactoe
  4. Select your Development Team
  5. Xcode auto-manages provisioning profiles

ios/Runner/Info.plist:
  - Set CFBundleDisplayName to "Tic-Tac-Toe"
  - Ensure NSAppTransportSecurity allows your domain (or use SSL only)
```

#### Build & Distribute
```bash
# Build for iOS
flutter build ios --release

# Then in Xcode:
# Product → Archive → Distribute App → App Store Connect (TestFlight)

# Share via TestFlight invite link
# Or for ad-hoc: export IPA and share directly
```

### D.5 Conditional Imports Pattern

For any code that uses platform-specific APIs (like `dart:html` on web), use the
conditional import pattern:

```
lib/utils/
  ├── platform_interface.dart     # Abstract interface
  ├── platform_web.dart           # Web implementation (dart:html)
  ├── platform_mobile.dart        # Mobile stub implementation
  └── platform_utils.dart         # Conditional export
```

```dart
// platform_interface.dart
abstract class PlatformHelper {
  String getDeviceId();
  void setupVisibilityListener(VoidCallback onVisible);
}

// platform_utils.dart
export 'platform_mobile.dart'    // default
  if (dart.library.html) 'platform_web.dart';  // web override
```

> This pattern is only needed for the few cases where web vs mobile behavior
> genuinely diverges (visibility API, clipboard, share). For Nakama networking,
> the SDK handles it internally — no conditional imports needed.

### D.6 Web Build Optimization

```bash
# Production build with all optimizations
flutter build web \
  --release \
  --web-renderer canvaskit \
  --dart-define=FLUTTER_WEB_CANVASKIT_URL=canvaskit/ \
  --pwa-strategy offline-first

# Resulting build/web/ folder structure:
# ├── index.html          (~2KB)
# ├── main.dart.js        (~500KB-1MB compressed)
# ├── canvaskit/           (~3MB, cached after first load)
# ├── manifest.json
# ├── flutter_service_worker.js  (PWA offline caching)
# ├── assets/
# └── icons/

# Total first-load: ~4-5MB (subsequent loads: <100KB from cache)
# Acceptable for a game — CanvasKit is cached aggressively by the service worker.
```

### D.7 Web Deployment Update Script

```bash
#!/bin/bash
# deploy-web.sh — Run on VPS after building locally

# Build on dev machine
cd client/
flutter build web --release --web-renderer canvaskit

# Copy to VPS (from dev machine)
rsync -avz build/web/ user@your-vps:/app/tictactoe/web-build/

# On VPS: Nginx picks up changes immediately (static files, no restart needed)
```

---

*This blueprint is a complete reference for implementation. Each section can be worked through sequentially following the phased timeline in Section 9. All platforms (Web, Android, iOS) are covered throughout.*
