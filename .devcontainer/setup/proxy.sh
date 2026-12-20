#!/bin/sh
# Private Go module proxy (runs inside the container). Starts a local nginx TLS
# proxy for GO_PRIVATE_PROXY_HOST, points the host name to it in /etc/hosts,
# configures Git to authenticate with GIT_CONFIG_TOKEN and sets GOPRIVATE,
# GONOSUMDB and GONOPROXY. The token is written only to the container's Git
# configuration, never to the repository.
#
# Runs only when GO_PRIVATE_PROXY_HOST, GO_PRIVATE_PROXY_PORT,
# GIT_CONFIG_DEV_USERNAME and GIT_CONFIG_TOKEN are all set
# (.devcontainer/.env.local). Run by `make setup`; safe to re-run, for example
# to start nginx again after a container restart:  make setup-proxy
set -e

log()  { echo "> $*"; }
info() { echo "  $*"; }
err()  { echo "[✘] $*"; exit 1; }

if [ -z "$GO_PRIVATE_PROXY_HOST" ] || [ -z "$GO_PRIVATE_PROXY_PORT" ] \
  || [ -z "$GIT_CONFIG_DEV_USERNAME" ] || [ -z "$GIT_CONFIG_TOKEN" ]; then
  info "Go private proxy env vars not set, skipping proxy setup"
  exit 0
fi

CERT=/etc/ssl/certs/go-proxy-local.crt
KEY=/etc/ssl/private/go-proxy-local.key

log "Setup Go Private Proxy - $GO_PRIVATE_PROXY_HOST"

# DEPENDENCIES
if command -v nginx > /dev/null 2>&1 && command -v dig > /dev/null 2>&1 \
  && command -v openssl > /dev/null 2>&1; then
  info "nginx, dnsutils, openssl already installed"
else
  log "Installing dependencies..."
  sudo apt update && sudo apt install -y nginx dnsutils openssl > /dev/null 2>&1
  info "nginx, dnsutils, openssl installed"
fi

# RESOLVE IP
log "Resolving IP for $GO_PRIVATE_PROXY_HOST..."
PROXY_IP=$(dig +short "$GO_PRIVATE_PROXY_HOST" | grep -E '^[0-9]+\.' | head -1)
[ -z "$PROXY_IP" ] && err "Could not resolve IP for $GO_PRIVATE_PROXY_HOST"
info "IP resolved: $PROXY_IP"

# SELF-SIGNED CERTIFICATE, kept while it matches the host and is valid for a day
if [ -f "$CERT" ] && openssl x509 -in "$CERT" -noout -checkend 86400 > /dev/null 2>&1 \
  && openssl x509 -in "$CERT" -noout -checkhost "$GO_PRIVATE_PROXY_HOST" 2>/dev/null | grep -q 'does match'; then
  info "Certificate for $GO_PRIVATE_PROXY_HOST already present"
else
  log "Generating self-signed certificate..."
  sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout "$KEY" \
    -out "$CERT" \
    -subj "/CN=$GO_PRIVATE_PROXY_HOST" \
    -addext "subjectAltName=DNS:$GO_PRIVATE_PROXY_HOST" > /dev/null 2>&1
  info "Certificate generated"
fi

# TRUST SELF-SIGNED CERTIFICATE
if cmp -s "$CERT" /usr/local/share/ca-certificates/go-proxy-local.crt; then
  info "Certificate already trusted"
else
  log "Trusting self-signed certificate..."
  sudo cp "$CERT" /usr/local/share/ca-certificates/go-proxy-local.crt
  sudo update-ca-certificates > /dev/null 2>&1
  info "Certificate trusted"
fi

# NGINX CONFIGURATION (rewritten every run: the resolved IP may change)
log "Configuring nginx..."
sudo tee /etc/nginx/sites-available/go-proxy > /dev/null << EOF
server {
    listen 443 ssl;
    server_name $GO_PRIVATE_PROXY_HOST;

    ssl_certificate     $CERT;
    ssl_certificate_key $KEY;

    location / {
        proxy_pass            https://$PROXY_IP:$GO_PRIVATE_PROXY_PORT;
        proxy_ssl_server_name on;
        proxy_ssl_name        $GO_PRIVATE_PROXY_HOST;
        proxy_set_header      Host $GO_PRIVATE_PROXY_HOST;
        proxy_set_header      Accept-Encoding "";

        # Strip port from go-import meta-tag so Go can resolve the module path
        sub_filter            '$GO_PRIVATE_PROXY_HOST:$GO_PRIVATE_PROXY_PORT' '$GO_PRIVATE_PROXY_HOST';
        sub_filter_once       off;
    }
}
EOF

sudo rm -f /etc/nginx/sites-enabled/default
sudo ln -sf /etc/nginx/sites-available/go-proxy /etc/nginx/sites-enabled/go-proxy
sudo nginx -t > /dev/null 2>&1 || err "Invalid nginx configuration"
# Reload a running nginx instead of restarting it: the container has no init
# process to reap the old master, so a restart waits for it and fails
if sudo service nginx status > /dev/null 2>&1; then
  sudo nginx -s reload
  info "nginx configured and reloaded"
else
  sudo service nginx start > /dev/null 2>&1
  info "nginx configured and started"
fi

# HOSTS FILE. /etc/hosts is bind-mounted by Docker: rewrite it in place
# (cp), never replace it (sed -i)
log "Configuring /etc/hosts..."
if grep -qxF "127.0.0.1 $GO_PRIVATE_PROXY_HOST" /etc/hosts; then
  info "$GO_PRIVATE_PROXY_HOST already in /etc/hosts"
else
  hosts="$(mktemp)"
  grep -vF "$GO_PRIVATE_PROXY_HOST" /etc/hosts > "$hosts" || true
  echo "127.0.0.1 $GO_PRIVATE_PROXY_HOST" >> "$hosts"
  sudo cp "$hosts" /etc/hosts
  rm -f "$hosts"
  info "/etc/hosts updated"
fi

# GIT AUTHENTICATION
log "Configuring git authentication..."
git config --global url."https://$GIT_CONFIG_DEV_USERNAME:$GIT_CONFIG_TOKEN@$GO_PRIVATE_PROXY_HOST/".insteadOf "https://$GO_PRIVATE_PROXY_HOST/"
info "Git credentials configured"

# GO PRIVATE ENVIRONMENT
log "Configuring Go private env vars..."
go env -w GOPRIVATE="$GO_PRIVATE_PROXY_HOST/*"
go env -w GONOSUMDB="$GO_PRIVATE_PROXY_HOST/*"
go env -w GONOPROXY="$GO_PRIVATE_PROXY_HOST/*"
info "GOPRIVATE, GONOSUMDB, GONOPROXY set"

log "Proxy setup completed"
