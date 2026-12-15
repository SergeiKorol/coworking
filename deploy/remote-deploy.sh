#!/usr/bin/env bash
# Called on the VPS after ``git push`` to main (GitHub Actions or manual).
set -euo pipefail

APP_DIR="${APP_DIR:-/var/www/coworking}"
SERVICE_NAME="${SERVICE_NAME:-coworking}"
BRANCH="${BRANCH:-main}"

cd "${APP_DIR}"
git fetch origin "${BRANCH}"
git reset --hard "origin/${BRANCH}"
.venv/bin/pip install -r requirements.txt
sudo systemctl restart "${SERVICE_NAME}"
sudo systemctl is-active --quiet "${SERVICE_NAME}"
echo "Deploy OK: $(git rev-parse --short HEAD)"