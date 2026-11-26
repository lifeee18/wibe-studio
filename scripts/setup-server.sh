#!/usr/bin/env bash
# script setup awal server EC2 (Ubuntu 24.04) buat wibe-studio
# cara pakai: bash setup-server.sh https://github.com/<username>/wibe-studio.git "<isi public key deploy>"
set -euo pipefail

REPO_URL="${1:?cara pakai: bash setup-server.sh <url repo github> "<public key deploy>"}"
APP_DIR=/opt/wibe-studio
DEPLOY_USER=deploy
DEPLOY_PUBKEY="${2:-}"

echo "==> install docker"
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sudo sh
fi
sudo systemctl enable --now docker

echo "==> bikin user deploy (dipakai github actions)"
if ! id "${DEPLOY_USER}" >/dev/null 2>&1; then
  sudo useradd -m -s /bin/bash "${DEPLOY_USER}"
fi
sudo usermod -aG docker "${DEPLOY_USER}"
sudo usermod -aG docker "$(whoami)"
if [ -n "${DEPLOY_PUBKEY}" ]; then
  sudo mkdir -p /home/${DEPLOY_USER}/.ssh
  echo "${DEPLOY_PUBKEY}" | sudo tee /home/${DEPLOY_USER}/.ssh/authorized_keys >/dev/null
  sudo chown -R ${DEPLOY_USER}:${DEPLOY_USER} /home/${DEPLOY_USER}/.ssh
  sudo chmod 700 /home/${DEPLOY_USER}/.ssh
  sudo chmod 600 /home/${DEPLOY_USER}/.ssh/authorized_keys
  echo "    public key deploy terpasang"
fi

echo "==> clone repo ke ${APP_DIR}"
if [ ! -d "${APP_DIR}/.git" ]; then
  sudo git clone "${REPO_URL}" "${APP_DIR}"
fi
if [ ! -f "${APP_DIR}/.env" ]; then
  sudo cp "${APP_DIR}/.env.example" "${APP_DIR}/.env"
fi
sudo chown -R "${DEPLOY_USER}:${DEPLOY_USER}" "${APP_DIR}"
sudo chmod 600 "${APP_DIR}/.env"
sudo git config --system --add safe.directory "${APP_DIR}"

echo "==> tambah swap 1GB biar ga kehabisan RAM"
if ! swapon --show | grep -q /swapfile; then
  sudo fallocate -l 1G /swapfile && sudo chmod 600 /swapfile
  sudo mkswap /swapfile && sudo swapon /swapfile
  echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
fi

echo
echo "setup selesai. habis ini:"
echo "  1) sudo nano ${APP_DIR}/.env      (isi GRAFANA_ADMIN_PASSWORD)"
echo "  2) Push ke branch main / re-run workflow, nanti github actions yang deploy"
