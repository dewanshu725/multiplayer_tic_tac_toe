# Production Deployment

This guide covers deploying Multiplayer Tic-Tac-Toe to a production server. See the [README](README.md) for local development setup.

---

## Table of Contents

- [Prerequisites (All Options)](#prerequisites-all-options)
- [Option A: Docker Compose](#option-a-docker-compose-deployment)
- [Option B: Bare Metal (systemd + Nginx)](#option-b-bare-metal-deployment-systemd--nginx)
- [Building Mobile Apps](#building-mobile-apps)

---

## Prerequisites (All Options)

### 1. Domain & DNS

You need a domain with two A records pointing to your server's IP:

| Record | Hostname | Value |
|---|---|---|
| A | `<YOUR_DOMAIN>` | `<SERVER_IP>` |
| A | `play.<YOUR_DOMAIN>` | `<SERVER_IP>` |

- `<YOUR_DOMAIN>` — Nakama API (proxied through Nginx)
- `play.<YOUR_DOMAIN>` — Flutter web app (static files served by Nginx)

### 2. Update Client Config

Before building for production, update `client/lib/config/app_config.dart`:

```dart
static String get nakamaHost {
  if (kReleaseMode) {
    return 'yourdomain.com';  // <-- replace with your actual domain
  }
  // ...dev config stays the same
}
```

### 3. Build Artifacts

```bash
# Build server module
cd server && npm run build
# Output: server/build/index.js

# Build Flutter web app
cd client && flutter build web
# Output: client/build/web/
```

---

## Option A: Docker Compose Deployment

Best for quick setup with minimal server configuration.

### 1. Configure environment variables

```bash
cp .env.example .env
```

Edit `.env` and fill in all values. Generate random keys with:

```bash
openssl rand -hex 16   # run 4 times for the 4 keys
```

### 2. Customize Nginx config

The repo includes `nginx/default.conf`. Replace all instances of `yourdomain.com` with your actual domain:

```bash
sed -i 's/yourdomain\.com/<YOUR_DOMAIN>/g' nginx/default.conf
```

For Docker Compose, the upstream already points to the `nakama` container — no change needed.

### 3. Deploy

```bash
# SSH into your server
ssh user@<SERVER_IP>

# Clone the repo
git clone <REPO_URL> /opt/tictactoe
cd /opt/tictactoe

# Copy server build artifacts
mkdir -p data/modules
cp server/build/index.js data/modules/index.js

# Copy Flutter web build
mkdir -p web-build
cp -r client/build/web/* web-build/

# Configure environment
cp .env.example .env
nano .env   # fill in your values

# Get SSL certificates (first time)
# Temporarily comment out the 443 server blocks in nginx/default.conf, then:
docker compose up -d nginx
docker compose run certbot certonly --webroot \
  -w /var/www/certbot \
  -d <YOUR_DOMAIN> -d play.<YOUR_DOMAIN>
# Uncomment the 443 blocks, then:
docker compose down

# Start everything
docker compose up -d

# Check logs
docker compose logs -f nakama
```

### 4. Verify

- `https://play.<YOUR_DOMAIN>` — Flutter web app loads
- `https://<YOUR_DOMAIN>/healthcheck` — Nakama responds
- `http://<SERVER_IP>:7351` — Nakama Console (restrict access in production)

---

## Option B: Bare Metal Deployment (systemd + Nginx)

Best for full control, lower resource usage, and servers where Docker isn't available.

### Prerequisites

- Ubuntu 22.04 or 24.04 LTS
- Root or sudo access
- PostgreSQL 14+ installed
- Nginx installed
- Node.js 18+ (for building the server module)
- Certbot (for SSL)

### 1. Install system dependencies

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y postgresql nginx certbot python3-certbot-nginx nodejs npm
```

### 2. Set up PostgreSQL

```bash
sudo -u postgres psql -c "CREATE USER nakama WITH PASSWORD '<DB_PASSWORD>';"
sudo -u postgres psql -c "CREATE DATABASE nakama OWNER nakama;"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE nakama TO nakama;"
```

### 3. Install Nakama binary

```bash
# Create nakama user and directories
sudo useradd -r -s /bin/false nakama
sudo mkdir -p /opt/nakama/data/modules
sudo chown -R nakama:nakama /opt/nakama

# Download Nakama
cd /opt/nakama
sudo curl -L -o nakama.tar.gz \
  https://github.com/heroiclabs/nakama/releases/download/v3.38.0/nakama-3.38.0-linux-amd64.tar.gz
sudo tar -xzf nakama.tar.gz && sudo rm nakama.tar.gz
sudo chown -R nakama:nakama /opt/nakama
```

### 4. Configure Nakama

Create `/opt/nakama/data/local.yml`:

```yaml
name: tictactoe-prod
data_dir: "/opt/nakama/data/"

logger:
  stdout: true
  level: "info"
  format: "json"

console:
  port: 7351
  username: "admin"
  password: "<CONSOLE_PASSWORD>"

socket:
  server_key: "<SERVER_KEY>"

session:
  encryption_key: "<ENCRYPTION_KEY>"

runtime:
  http_key: "<HTTP_KEY>"
  js_entrypoint: "/opt/nakama/data/modules/index.js"

matchmaker:
  interval_sec: 5
  max_intervals: 6
  rev_precision: true
```

Generate secure keys:

```bash
openssl rand -hex 16   # Run 3 times for server_key, encryption_key, http_key
openssl rand -base64 24 # For console password
```

### 5. Deploy the server module

Build on your local machine (or on the server if Node.js is installed):

```bash
cd server
npm install && npm run build

# Copy to server
scp build/index.js user@<SERVER_IP>:/opt/nakama/data/modules/index.js
```

On the server, fix ownership:

```bash
sudo chown nakama:nakama /opt/nakama/data/modules/index.js
```

### 6. Run database migrations

```bash
sudo -u nakama /opt/nakama/nakama migrate up \
  --database.address "nakama:<DB_PASSWORD>@127.0.0.1:5432/nakama?sslmode=disable"
```

### 7. Create systemd service

Create `/etc/systemd/system/nakama.service`:

```ini
[Unit]
Description=Nakama Game Server
Documentation=https://heroiclabs.com/docs/nakama/
After=network-online.target postgresql.service
Wants=network-online.target
Requires=postgresql.service

[Service]
Type=simple
User=nakama
Group=nakama
WorkingDirectory=/opt/nakama

ExecStart=/opt/nakama/nakama \
  --config /opt/nakama/data/local.yml \
  --database.address "nakama:<DB_PASSWORD>@127.0.0.1:5432/nakama?sslmode=disable"

Restart=on-failure
RestartSec=5
LimitNOFILE=65535

# Security hardening
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/opt/nakama/data
PrivateTmp=true

# Logging
StandardOutput=journal
StandardError=journal
SyslogIdentifier=nakama

[Install]
WantedBy=multi-user.target
```

Enable and start:

```bash
sudo systemctl daemon-reload
sudo systemctl enable nakama
sudo systemctl start nakama
sudo systemctl status nakama
```

Check logs:

```bash
sudo journalctl -u nakama -f
```

You should see `Tic-Tac-Toe module loaded successfully` in the output.

### 8. Deploy Flutter web app

Build the web app (on your local machine):

```bash
cd client
flutter build web
```

Copy to server:

```bash
ssh user@<SERVER_IP> "sudo mkdir -p /var/www/ttt"
scp -r build/web/* user@<SERVER_IP>:/tmp/ttt-web/
ssh user@<SERVER_IP> "sudo cp -r /tmp/ttt-web/* /var/www/ttt/ && sudo chown -R www-data:www-data /var/www/ttt"
```

### 9. Configure Nginx

Copy the provided `nginx/default.conf` as a starting point:

```bash
sudo cp nginx/default.conf /etc/nginx/sites-available/tictactoe
```

Edit `/etc/nginx/sites-available/tictactoe` and make two changes:

1. Replace `yourdomain.com` / `play.yourdomain.com` with your actual domains
2. Change the upstream to point to localhost instead of the Docker container name:

```nginx
upstream nakama_api {
    server 127.0.0.1:7350;   # <-- localhost instead of "nakama:7350"
}
```

Enable the site:

```bash
sudo ln -sf /etc/nginx/sites-available/tictactoe /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
```

### 10. Obtain SSL certificates

```bash
sudo mkdir -p /var/www/certbot

sudo certbot certonly --webroot \
  -w /var/www/certbot \
  -d <YOUR_DOMAIN> \
  -d play.<YOUR_DOMAIN> \
  --agree-tos \
  --email <YOUR_EMAIL>

sudo systemctl reload nginx
```

Certbot auto-renews via a systemd timer. Verify:

```bash
sudo certbot renew --dry-run
```

### 11. Firewall

```bash
sudo ufw allow 80/tcp      # HTTP (redirect to HTTPS)
sudo ufw allow 443/tcp     # HTTPS (Nginx)
sudo ufw allow 7349/tcp    # gRPC (mobile clients connect directly)
# Do NOT expose 7350 or 7351 — Nginx proxies 7350, and 7351 (console) should be restricted
sudo ufw enable
```

To access the Nakama Console (port 7351) securely, use an SSH tunnel:

```bash
ssh -L 7351:127.0.0.1:7351 user@<SERVER_IP>
# Then open http://127.0.0.1:7351 in your local browser
```

### 12. Updating the deployment

When you make changes to the server module or client:

```bash
# Update server module
scp server/build/index.js user@<SERVER_IP>:/opt/nakama/data/modules/index.js
ssh user@<SERVER_IP> "sudo chown nakama:nakama /opt/nakama/data/modules/index.js && sudo systemctl restart nakama"

# Update web app
scp -r client/build/web/* user@<SERVER_IP>:/tmp/ttt-web/
ssh user@<SERVER_IP> "sudo cp -r /tmp/ttt-web/* /var/www/ttt/ && sudo chown -R www-data:www-data /var/www/ttt"
# No Nginx restart needed — files are served statically
```

---

## Building Mobile Apps

### Android APK

```bash
cd client
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Android App Bundle (Play Store)

```bash
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

### iOS (requires macOS + Xcode)

```bash
flutter build ios --release
# Then: Xcode > Product > Archive > Distribute App
```
