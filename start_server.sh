#!/bin/bash
# Start Nakama server locally for development
# Prerequisites: PostgreSQL running on localhost:5432 with database 'nakama'

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NAKAMA_DIR="$SCRIPT_DIR/nakama"
SERVER_DIR="$SCRIPT_DIR/server"

# PostgreSQL user — defaults to your macOS username.
# Override: PG_USER=postgres ./start_server.sh
PG_USER="${PG_USER:-$(whoami)}"

# Build TypeScript server module
echo "Building server module..."
cd "$SERVER_DIR"
npx tsc
cp build/index.js "$NAKAMA_DIR/data/modules/index.js"
echo "Server module built and copied."

# Run migrations
echo "Running Nakama migrations..."
cd "$NAKAMA_DIR"
./nakama migrate up --database.address "$PG_USER@127.0.0.1:5432/nakama?sslmode=disable"

# Start Nakama
echo "Starting Nakama server..."
echo "  Console: http://127.0.0.1:7351 (admin/password)"
echo "  HTTP API: http://127.0.0.1:7350"
echo "  gRPC: 127.0.0.1:7349"
echo "  PG User: $PG_USER"
echo ""
./nakama \
  --config data/local.yml \
  --database.address "$PG_USER@127.0.0.1:5432/nakama?sslmode=disable"
