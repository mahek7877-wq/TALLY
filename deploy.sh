#!/usr/bin/env bash
# Personal Tally Ledger – one-shot installer for Ubuntu / Debian servers.
# Run as root from inside the unzipped project folder:   bash deploy.sh
set -euo pipefail

APP_DIR=/opt/personal-tally-ledger
DATA_DIR=/var/lib/personal-tally-ledger/data
SERVICE=personal-tally-ledger
PORT=3000

if [ "$(id -u)" -ne 0 ]; then echo "Please run as root (sudo bash deploy.sh)"; exit 1; fi
if [ ! -f package.json ] || ! grep -q personal-tally-ledger package.json; then
  echo "Run this script from inside the PersonalTallyLedger folder."; exit 1
fi

echo "=== Personal Tally Ledger installer ==="
read -rp "Domain name (leave empty to use the server IP, no HTTPS): " DOMAIN
while true; do
  read -rp "App login User ID: " APP_USER
  [ ${#APP_USER} -ge 3 ] && [[ "$APP_USER" != *"'"* ]] && break
  echo "User ID must be at least 3 characters and must not contain a ' (single quote)."
done
while true; do
  read -rsp "App login Password (min 6 chars): " APP_PASS; echo
  read -rsp "Confirm Password: " APP_PASS2; echo
  [ "$APP_PASS" = "$APP_PASS2" ] && [ ${#APP_PASS} -ge 6 ] && [[ "$APP_PASS" != *"'"* ]] && break
  echo "Passwords do not match, are shorter than 6 characters, or contain a ' (single quote). Try again."
done
EMAIL=""
if [ -n "$DOMAIN" ]; then read -rp "Email for the free SSL certificate (Let's Encrypt): " EMAIL; fi

echo "--- Installing system packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y curl ca-certificates nginx rsync
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 20 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs
fi
echo "Node $(node -v)"

echo "--- Copying app to $APP_DIR"
id -u ptl >/dev/null 2>&1 || useradd --system --home "$APP_DIR" --shell /usr/sbin/nologin ptl
mkdir -p "$APP_DIR" "$DATA_DIR"
rsync -a --delete --exclude node_modules --exclude .next ./ "$APP_DIR/"
chown -R ptl:ptl "$APP_DIR" "$DATA_DIR"
chmod 700 "$DATA_DIR"

echo "--- Installing dependencies and building (takes a few minutes)"
cd "$APP_DIR"
sudo -u ptl npm ci --no-audit --no-fund
sudo -u ptl env NEXT_TELEMETRY_DISABLED=1 npx next build

echo "--- Writing secrets (root-only file)"
umask 077
cat > /etc/$SERVICE.env <<EOF
NODE_ENV=production
NEXT_TELEMETRY_DISABLED=1
LEDGER_DATA_DIR=$DATA_DIR
LEDGER_USER='$APP_USER'
LEDGER_PASSWORD='$APP_PASS'
EOF
umask 022

echo "--- Creating systemd service"
cat > /etc/systemd/system/$SERVICE.service <<EOF
[Unit]
Description=Personal Tally Ledger
After=network.target

[Service]
Type=simple
User=ptl
WorkingDirectory=$APP_DIR
EnvironmentFile=/etc/$SERVICE.env
ExecStart=$(command -v node) $APP_DIR/node_modules/next/dist/bin/next start -p $PORT -H 127.0.0.1
Restart=always
RestartSec=3
NoNewPrivileges=true
ProtectSystem=full
ReadWritePaths=$DATA_DIR $APP_DIR/.next

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now $SERVICE
systemctl restart $SERVICE

echo "--- Configuring Nginx"
SERVER_NAME=${DOMAIN:-_}
cat > /etc/nginx/sites-available/$SERVICE <<EOF
server {
    listen 80;
    server_name $SERVER_NAME;
    client_max_body_size 50m;
    location / {
        proxy_pass http://127.0.0.1:$PORT;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
EOF
ln -sf /etc/nginx/sites-available/$SERVICE /etc/nginx/sites-enabled/$SERVICE
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

if command -v ufw >/dev/null; then
  ufw allow OpenSSH >/dev/null || true
  ufw allow 'Nginx Full' >/dev/null || true
fi

if [ -n "$DOMAIN" ]; then
  echo "--- Getting free HTTPS certificate for $DOMAIN"
  apt-get install -y certbot python3-certbot-nginx
  certbot --nginx -d "$DOMAIN" --non-interactive --agree-tos -m "$EMAIL" --redirect || \
    echo "!! SSL failed. Make sure the domain's DNS A-record points to this server, then run: certbot --nginx -d $DOMAIN"
fi

sleep 3
if curl -fsS -o /dev/null http://127.0.0.1:$PORT/api/auth/status; then
  IP=$(curl -fsS https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')
  echo
  echo "============================================================"
  echo " ✅ Personal Tally Ledger is running"
  if [ -n "$DOMAIN" ]; then echo "    Link:  https://$DOMAIN"; else echo "    Link:  http://$IP"; fi
  echo "    Login: $APP_USER / (the password you just entered)"
  echo "    Data:  $DATA_DIR/vault.enc (encrypted)"
  echo "    Logs:  journalctl -u $SERVICE -f"
  echo "============================================================"
else
  echo "!! App did not start. Check: journalctl -u $SERVICE -n 50"
fi
