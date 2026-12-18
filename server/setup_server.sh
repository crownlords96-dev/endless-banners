#!/usr/bin/env bash
# Crown 96 Arena server: one-time setup on a fresh Ubuntu 22.04/24.04 VM
# (Oracle Cloud Always Free, or any other). Run on the VM as the default user:
#
#   curl -fsSL https://raw.githubusercontent.com/crownlords96-dev/endless-banners/main/server/setup_server.sh | bash
#
# Before the Arena is merged into main, take it from its branch:
#   curl -fsSL https://raw.githubusercontent.com/crownlords96-dev/endless-banners/feat/arena-online/server/setup_server.sh | BRANCH=feat/arena-online bash
# Run it again any time to update the server to the newest code (data is kept).
#
# It installs Node.js and Caddy, copies the server to /opt/crown96-arena,
# runs it as a service on port 8096 and puts HTTPS (wss://) in front of it
# with a free certificate for <your-ip>.sslip.io. At the end it prints the
# address to put in scripts/online.gd (ARENA_URL).
set -euo pipefail

REPO=https://github.com/crownlords96-dev/endless-banners
DIR=/opt/crown96-arena
BRANCH=${BRANCH:-main}

echo "== packages"
sudo apt-get update -y
sudo apt-get install -y curl git ca-certificates gnupg debian-keyring debian-archive-keyring apt-transport-https
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 18 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi
if ! command -v caddy >/dev/null; then
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
  sudo apt-get update -y
  sudo apt-get install -y caddy
fi

echo "== server files"
TMP=$(mktemp -d)
git clone --depth 1 -b "$BRANCH" "$REPO" "$TMP/repo"
sudo mkdir -p "$DIR"
sudo cp "$TMP/repo/server/arena_server.js" "$TMP/repo/server/firebase_token.js" "$TMP/repo/server/package.json" "$TMP/repo/server/package-lock.json" "$DIR/"
rm -rf "$TMP"
sudo useradd --system --home "$DIR" --shell /usr/sbin/nologin crown96 2>/dev/null || true
sudo mkdir -p "$DIR/data"
sudo chown -R crown96:crown96 "$DIR"
(cd "$DIR" && sudo -u crown96 npm install --omit=optional --no-audit --no-fund)
sudo systemctl restart crown96-arena 2>/dev/null || true

echo "== service"
sudo tee /etc/systemd/system/crown96-arena.service >/dev/null <<EOF
[Unit]
Description=Crown 96 Arena server
After=network.target

[Service]
User=crown96
WorkingDirectory=$DIR
Environment=PORT=8096
Environment=DATA_DIR=$DIR/data
# players must be signed in to Firebase (the game does it by itself); 0 = off
Environment=VERIFY_TOKENS=1
Environment=FIREBASE_PROJECT_ID=crown96-88dc3
ExecStart=/usr/bin/node $DIR/arena_server.js
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now crown96-arena

echo "== HTTPS (wss://) with Caddy"
IP=$(curl -fsSL https://api.ipify.org)
HOST="$(echo "$IP" | tr . -).sslip.io"
sudo tee /etc/caddy/Caddyfile >/dev/null <<EOF
$HOST {
	reverse_proxy 127.0.0.1:8096
}
EOF
sudo systemctl restart caddy

echo "== firewall (ports 80 and 443)"
# Oracle's Ubuntu images block ports in iptables as well as in the cloud console
if sudo iptables -L INPUT -n | grep -q "REJECT"; then
  sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 80 -j ACCEPT
  sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 443 -j ACCEPT
  sudo netfilter-persistent save 2>/dev/null || true
fi

sleep 3
echo
echo "Done. Check: curl https://$HOST/health"
echo "Put this in scripts/online.gd ARENA_URL:  wss://$HOST"
