# Multiplayer Tic-Tac-Toe

A real-time multiplayer Tic-Tac-Toe game with server-authoritative architecture.

**Tech Stack**: Flutter (Dart) + Nakama (TypeScript Runtime) + PostgreSQL
**Platforms**: Web, Android, iOS — single codebase

## Live demo

Try the hosted build in your browser:

**[http://209.182.232.93/tictactoe](http://209.182.232.93/tictactoe)**

---

## Quick Start (macOS)

> For detailed explanations of each step, see [Development Setup](#development-setup).

```bash
# 1. Install prerequisites: Flutter 3.19+, Node 18+, PostgreSQL
# 2. Server
cd server && npm install && npm run build && cd ..

# 3. Download Nakama binary (first time only — see "Download Nakama" section below)

# 4. Create PostgreSQL database
psql -U $(whoami) -d postgres -c "CREATE DATABASE nakama;"

# 5. Start the server (uses your macOS username as PG user by default)
./start_server.sh

# 6. In a new terminal — run the client
cd client && flutter pub get && flutter run -d chrome
```

---

## Table of Contents

- [Live demo](#live-demo)
- [Features](#features)
- [Architecture](#architecture)
- [Project Structure](#project-structure)
- [Development Setup](#development-setup)
  - [Prerequisites](#prerequisites)
  - [1. Server Setup](#1-server-setup)
  - [2. Client Setup](#2-client-setup)
  - [3. Running Locally](#3-running-locally)
  - [Development Workflow](#development-workflow)
- [Configuration Reference](#configuration-reference)
- [Testing Multiplayer Locally](#testing-multiplayer-locally)
- [Troubleshooting](#troubleshooting)
- [Custom RPCs](#custom-rpcs)
- [Production Deployment](#production-deployment)
- [License](#license)

---

## Features

- Real-time multiplayer via WebSocket (cross-platform: web <-> mobile)
- Server-authoritative game logic (anti-cheat)
- Automatic matchmaking (random opponent)
- Private game rooms (play with friends via match code)
- Global leaderboard with win/loss/streak tracking
- Timed game mode (30s per turn with auto-forfeit)
- Graceful disconnect handling (30s reconnection window)
- Concurrent game support (unlimited simultaneous matches)
- Responsive UI — works on desktop browsers, mobile browsers, and native apps
- Dark gaming theme with animated X/O placement

---

## Architecture

```
                         ┌─────────────────────┐
                         │    Nakama Server     │
                         │  (Game Logic - TS)   │
                         │                      │
                         │  - Auth              │
┌──────────────┐         │  - Match Handler     │         ┌──────────────┐
│  PostgreSQL  │◄────────│  - Matchmaker        │         │    Nginx     │
│  (Database)  │         │  - Leaderboard       │◄────────│  (optional)  │
└──────────────┘         │  - RPC Functions     │         └──────┬───────┘
                         └──────────┬───────────┘                │
                                    │                            │
                         WebSocket + HTTP/gRPC            HTTPS / WSS
                                    │                            │
              ┌─────────────────────┼─────────────────────┐      │
              │                     │                     │      │
        ┌─────┴──────┐     ┌───────┴──────┐     ┌────────┴─────┐
        │  Flutter   │     │   Flutter    │     │   Flutter    │
        │  Web App   │     │   Android   │     │   iOS App    │
        │ (REST+WSS) │     │  (gRPC+WSS) │     │  (gRPC+WSS)  │
        └────────────┘     └──────────────┘     └──────────────┘
```

### Key Design Decisions

- **Server-Authoritative**: All game logic (move validation, win detection, turn management, timer enforcement) runs on the Nakama server. The client is a "dumb terminal" that sends intents and renders state.
- **Authoritative Multiplayer**: Uses `nk.matchCreate()` with a registered match handler, NOT client-relayed matches. This prevents cheating.
- **State Management**: Riverpod for Flutter — clean separation of Nakama service layer from UI.
- **Protocol**: Nakama Dart SDK automatically uses REST on web, gRPC on mobile. WebSocket for realtime on all platforms.

---

## Project Structure

```
multiplayer_tic_tac_toe/
├── server/                          # Nakama TypeScript runtime
│   ├── src/
│   │   ├── main.ts                  # InitModule — registers all handlers
│   │   ├── match_handler.ts         # Authoritative match handler (core game logic)
│   │   ├── match_rpc.ts             # RPC functions (find_match, create_private)
│   │   ├── matchmaker.ts            # Matchmaker matched hook
│   │   ├── leaderboard.ts           # Leaderboard + player stats
│   │   ├── types.ts                 # Shared types, interfaces, OpCodes
│   │   └── utils.ts                 # Win detection, helpers
│   ├── build/                       # Compiled JS output (index.js)
│   ├── package.json
│   └── tsconfig.json
│
├── client/                          # Flutter app (Web + Android + iOS)
│   ├── lib/
│   │   ├── main.dart                # App entry point
│   │   ├── config/                  # App config, theme, routes
│   │   ├── services/               # Nakama, auth, match, leaderboard services
│   │   ├── providers/              # Riverpod state management
│   │   ├── models/                 # GameState, PlayerInfo, LeaderboardEntry
│   │   ├── screens/                # All app screens (8 screens)
│   │   ├── widgets/                # Reusable widgets (board, cell, timer, etc.)
│   │   └── utils/                  # OpCodes, platform utils
│   └── pubspec.yaml
│
├── nakama/                          # Nakama server binary (dev only)
│   ├── nakama                       # Binary (downloaded, not committed)
│   └── data/
│       ├── local.yml                # Dev server config
│       └── modules/index.js         # Compiled game module
│
├── nginx/                           # Nginx config (used in production)
│   └── default.conf
├── docker-compose.yml               # Docker Compose for production
├── .env.example                     # Template for production env vars
├── start_server.sh                  # One-command dev server start
├── DEPLOYMENT.md                    # Production deployment guide
└── README.md
```

---

## Development Setup

### Prerequisites

| Tool | Version | Install |
|---|---|---|
| **Flutter SDK** | 3.19+ | [flutter.dev/get-started](https://flutter.dev/docs/get-started/install) |
| **Node.js** | 18+ | [nodejs.org](https://nodejs.org/) |
| **PostgreSQL** | 12+ | [postgresql.org](https://www.postgresql.org/download/) or [Postgres.app](https://postgresapp.com/) (macOS) |
| **Nakama binary** | 3.38.0 | Downloaded manually (see below) |

Verify your tools:

```bash
flutter --version    # Flutter 3.19+
node --version       # v18+
npm --version        # 10+
psql --version       # PostgreSQL 12+
pg_isready           # Should say "accepting connections"
```

---

### 1. Server Setup

#### a) Install dependencies and build

```bash
cd server
npm install
npm run build
# Output: server/build/index.js
```

#### b) Download Nakama binary (first time only)

First, check your architecture:

```bash
uname -m
# arm64 → Apple Silicon (M1/M2/M3/M4)
# x86_64 → Intel Mac
```

Download from [Nakama releases](https://github.com/heroiclabs/nakama/releases/tag/v3.38.0):

```bash
mkdir -p nakama && cd nakama

# macOS (Apple Silicon — arm64)
curl -L -o nakama.tar.gz https://github.com/heroiclabs/nakama/releases/download/v3.38.0/nakama-3.38.0-darwin-arm64.tar.gz

# macOS (Intel — x86_64)
curl -L -o nakama.tar.gz https://github.com/heroiclabs/nakama/releases/download/v3.38.0/nakama-3.38.0-darwin-amd64.tar.gz

# Linux (x64)
curl -L -o nakama.tar.gz https://github.com/heroiclabs/nakama/releases/download/v3.38.0/nakama-3.38.0-linux-amd64.tar.gz

tar -xzf nakama.tar.gz && rm nakama.tar.gz
mkdir -p data/modules
cd ..
```

#### c) Create the PostgreSQL database

```bash
# If you installed via Postgres.app or Homebrew on macOS (trust auth — most common):
psql -U $(whoami) -d postgres -c "CREATE DATABASE nakama;"

# If you see "FATAL: password authentication failed", use the postgres superuser instead:
psql -U postgres -c "CREATE DATABASE nakama;"
```

#### d) Start the server

The recommended way is the convenience script, which builds the TypeScript module, copies it, runs migrations, and starts Nakama — all in one command:

```bash
./start_server.sh
```

The script uses your macOS username as the PostgreSQL user by default. To override:

```bash
PG_USER=postgres ./start_server.sh
```

Once running, you should see:

```
Tic-Tac-Toe module loaded successfully
```

Verify:
- **Nakama Console**: [http://127.0.0.1:7351](http://127.0.0.1:7351) — login with `admin` / `password`
- **HTTP API**: [http://127.0.0.1:7350](http://127.0.0.1:7350)
- **gRPC**: `127.0.0.1:7349`

<details>
<summary><strong>Manual startup (if you need more control)</strong></summary>

Instead of `start_server.sh`, you can run each step individually:

```bash
# 1. Copy the compiled module
cp server/build/index.js nakama/data/modules/index.js

# 2. Run database migrations (replace <PG_USER> with your PostgreSQL username)
cd nakama
./nakama migrate up --database.address "<PG_USER>@127.0.0.1:5432/nakama?sslmode=disable"

# 3. Start Nakama
./nakama \
  --config data/local.yml \
  --database.address "<PG_USER>@127.0.0.1:5432/nakama?sslmode=disable"
```

</details>

---

### 2. Client Setup

```bash
cd client
flutter pub get
```

Verify the project builds:

```bash
flutter analyze      # Should show "No issues found!"
```

---

### 3. Running Locally

**Terminal 1 — Start the server:**

```bash
./start_server.sh
```

**Terminal 2 — Run the Flutter client:**

```bash
cd client

# Web (recommended for development)
flutter run -d chrome

# Android emulator
flutter run -d <EMULATOR_ID>

# iOS simulator (macOS only)
flutter run -d <SIMULATOR_ID>
```

The client auto-connects to `127.0.0.1:7350` in debug mode.

> **Android emulator note**: The emulator can't reach `127.0.0.1` on the host.
> The app is configured to use `10.0.2.2` (Android emulator's alias for host localhost).
> If using a physical device, update `client/lib/config/app_config.dart` to use your machine's LAN IP.

> **iOS simulator note**: The simulator uses `127.0.0.1` like the host. No changes needed.

---

### Development Workflow

**Server changes**: Edit files in `server/src/`, then re-run `./start_server.sh` (it rebuilds automatically). You must restart Nakama for server changes to take effect.

**Client changes**: Hot reload works for most UI changes (`r` in terminal). For service/provider changes, do a hot restart (`R` in terminal).

**CORS note**: The dev server config (`nakama/data/local.yml`) includes CORS response headers that allow the Flutter web client to connect from `127.0.0.1`. These are configured as:

```yaml
socket:
  response_headers:
    - "Access-Control-Allow-Origin=*"
    - "Access-Control-Allow-Methods=GET,HEAD,POST,PUT,DELETE,PATCH,OPTIONS"
    - "Access-Control-Allow-Headers=Accept,Authorization,Content-Type,X-Requested-With"
    - "Access-Control-Max-Age=3600"
```

In production, Nginx handles CORS instead — see [DEPLOYMENT.md](DEPLOYMENT.md).

---

## Configuration Reference

### Ports

| Port | Service | Used in Dev? | Exposed in Prod? |
|---|---|---|---|
| `7349` | Nakama gRPC | Yes | Yes (for mobile clients) |
| `7350` | Nakama HTTP API | Yes | No (proxied by Nginx on 443) |
| `7351` | Nakama Console | Yes | No (SSH tunnel only) |
| `80` | Nginx HTTP | No | Yes (redirects to 443) |
| `443` | Nginx HTTPS | No | Yes (web app + API) |
| `5432` | PostgreSQL | Yes | No (localhost only) |

### Server Config (`nakama/data/local.yml`)

| Key | Dev Default | Description |
|---|---|---|
| `console.port` | `7351` | Admin console port |
| `console.username` | `admin` | Console login |
| `console.password` | `password` | Console password (**change in prod!**) |
| `runtime.js_entrypoint` | `data/modules/index.js` | Path to compiled game logic |
| `matchmaker.interval_sec` | `5` | How often matchmaker checks for pairs |
| `logger.level` | `debug` / `info` | Log verbosity |

### Client Config (`client/lib/config/app_config.dart`)

| Setting | Dev | Prod |
|---|---|---|
| `nakamaHost` | `127.0.0.1` (web) / `10.0.2.2` (Android) | `<YOUR_DOMAIN>` |
| `ssl` | `false` | `true` |
| `serverKey` | `defaultkey` | Your custom key |
| `httpPort` | `7350` | `443` |

---

## Testing Multiplayer Locally

> Ensure the server is running first — see [Running Locally](#3-running-locally).

You need **two clients** connected to the same Nakama server:

### Easiest: Two browser tabs

1. `flutter run -d chrome` opens the app in Chrome
2. Open a **second tab** at `http://localhost:<PORT>` (the port shown in terminal)
3. Both tabs auto-authenticate as different users (unique device IDs)
4. Tap "Play Classic" in both tabs — they'll matchmake against each other

### Cross-platform: Browser + Emulator

1. Run the web app in Chrome: `flutter run -d chrome`
2. Run on Android emulator: `flutter run -d <EMULATOR_ID>`
3. Both connect to the same Nakama server — play against yourself cross-platform

### What to verify

- Both players see the matchmaking screen
- After a few seconds, both land on the game screen
- Player X sees "Your Turn", Player O sees "Opponent's Turn"
- Tapping a cell updates both boards simultaneously
- Game ends correctly with win/draw
- Result screen shows for both players
- Leaderboard updates after the game

### Timed mode test

1. Both tap "Play Timed (30s)"
2. Verify countdown timer appears and syncs
3. Let the timer run out — the slow player forfeits automatically

### Disconnect test

1. During a game, close one browser tab
2. The other player sees "Opponent disconnected"
3. After 30 seconds, the remaining player wins by forfeit

---

## Troubleshooting

### Server won't start

```
Error: database connection failed
```
- Verify PostgreSQL is running: `pg_isready`
- Verify the database exists: `psql -U $(whoami) -d nakama -c "SELECT 1;"`
- Check the connection string — `start_server.sh` uses `$(whoami)` as the PG user by default. Override with `PG_USER=postgres ./start_server.sh` if needed.

### Client can't connect

```
Connection refused / WebSocket error
```
- Is the Nakama server running? Check `http://127.0.0.1:7350`
- **Web**: Check browser console for CORS errors (should not happen in dev since same origin)
- **Android emulator**: Ensure `app_config.dart` uses `10.0.2.2` not `127.0.0.1`
- **Physical device**: Use your machine's LAN IP (e.g., `192.168.1.x`) in `app_config.dart`

### Matchmaking not finding opponents

- You need **two** clients searching simultaneously
- Both must use the same `gameMode` (`classic` or `timed`)
- Matchmaker checks every 5 seconds — wait at least 5-10 seconds
- Check Nakama Console > Status for connected users

### CORS errors in production (web only)

- Verify Nginx config has the CORS headers for your web app domain
- The `Access-Control-Allow-Origin` must exactly match `https://play.<YOUR_DOMAIN>`
- Ensure the `if ($http_origin ...)` regex matches your domain

### SSL certificate issues

```bash
# Check certificate status
sudo certbot certificates

# Force renewal
sudo certbot renew --force-renewal

# Reload Nginx after renewal
sudo systemctl reload nginx
```

### Checking Nakama logs

```bash
# Local development
# Logs print to the terminal where you started Nakama

# systemd deployment
sudo journalctl -u nakama -f --no-pager

# Docker deployment
docker compose logs -f nakama
```

### Database reset (development only)

```bash
# Drop and recreate the database (loses all data!)
psql -U $(whoami) -d postgres -c "DROP DATABASE nakama;"
psql -U $(whoami) -d postgres -c "CREATE DATABASE nakama;"

# Re-run migrations
cd nakama && ./nakama migrate up --database.address "$(whoami)@127.0.0.1:5432/nakama?sslmode=disable"
```

---

## Custom RPCs

| RPC ID | Purpose | Input | Output |
|---|---|---|---|
| `find_match` | Find or create a match | `{ "gameMode": "classic" \| "timed" }` | `{ "matchId": "..." }` |
| `create_private` | Create private room | `{ "gameMode": "classic" \| "timed" }` | `{ "matchId": "..." }` |
| `get_leaderboard` | Fetch global leaderboard | `{ "limit": 20, "cursor?": "..." }` | `{ "records": [...], "ownerRecord": {...}, "nextCursor": "..." }` |

---

## Production Deployment

See [DEPLOYMENT.md](DEPLOYMENT.md) for full production deployment instructions covering:

- **Option A**: Docker Compose — quick setup with minimal configuration
- **Option B**: Bare Metal (systemd + Nginx) — full control, lower resource usage
- **Building Mobile Apps** — Android APK/AAB and iOS builds

---

## License

MIT
