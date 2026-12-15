#!/usr/bin/env bash
# One-time VPS setup (Ubuntu 22.04). Run as user ``deploy`` (sudo allowed).
set -euo pipefail

APP_DIR="${APP_DIR:-/var/www/coworking}"
DOMAIN="${DOMAIN:-wolkcoworking.ru}"
REPO_URL="${REPO_URL:-https://github.com/SergeiKorol/coworking.git}"
SERVICE_NAME="coworking"

echo "==> Installing system packages"
sudo apt-get update -qq
sudo apt-get install -y -qq git python3 python3-venv python3-pip nginx certbot python3-certbot-nginx

echo "==> Preparing app directory: ${APP_DIR}"
sudo mkdir -p "${APP_DIR}"
sudo chown -R deploy:deploy "${APP_DIR}"

if [[ ! -d "${APP_DIR}/.git" ]]; then
  git clone "${REPO_URL}" "${APP_DIR}"
else
  echo "Repo already exists in ${APP_DIR}, skipping clone"
fi

cd "${APP_DIR}"
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt

if [[ ! -f .env ]]; then
  cp .env.example .env
  echo ""
  echo "!!! Edit ${APP_DIR}/.env (secrets, DATABASE_URL) before starting the service."
fi

mkdir -p instance

echo "==> systemd unit"
sudo cp deploy/coworking.service /etc/systemd/system/"${SERVICE_NAME}".service
sudo sed -i "s|/var/www/coworking|${APP_DIR}|g" /etc/systemd/system/"${SERVICE_NAME}".service
sudo systemctl daemon-reload
sudo systemctl enable "${SERVICE_NAME}"

echo "==> nginx site"
sudo cp deploy/nginx-wolkcoworking.conf /etc/nginx/sites-available/"${SERVICE_NAME}"
sudo sed -i "s|wolkcoworking.ru|${DOMAIN}|g" /etc/nginx/sites-available/"${SERVICE_NAME}"
sudo sed -i "s|/var/www/coworking|${APP_DIR}|g" /etc/nginx/sites-available/"${SERVICE_NAME}"
sudo ln -sf /etc/nginx/sites-available/"${SERVICE_NAME}" /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx

echo "==> sudoers (restart only, for GitHub Actions)"
echo "deploy ALL=(ALL) NOPASSWD: /bin/systemctl restart ${SERVICE_NAME}, /bin/systemctl status ${SERVICE_NAME}" | \
  sudo tee /etc/sudoers.d/"${SERVICE_NAME}"-deploy >/dev/null
sudo chmod 440 /etc/sudoers.d/"${SERVICE_NAME}"-deploy

echo "==> UFW (optional)"
if command -v ufw >/dev/null 2>&1; then
  sudo ufw allow OpenSSH || true
  sudo ufw allow 'Nginx Full' || true
fi

cat <<EOF

Bootstrap finished.

Next steps (manual):
  1. nano ${APP_DIR}/.env
     DATABASE_URL=sqlite:////${APP_DIR}/instance/coworking.db
  2. cd ${APP_DIR} && set -a && source .env && set +a
     export FLASK_APP=wsgi.py
     .venv/bin/flask db upgrade
  3. sudo systemctl start ${SERVICE_NAME}
  4. When DNS points here: sudo certbot --nginx -d ${DOMAIN} -d www.${DOMAIN}

Then add GitHub Actions secrets: VPS_HOST, VPS_USER=deploy, SSH_PRIVATE_KEY

EOF