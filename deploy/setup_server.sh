#!/usr/bin/env bash
# Prepares a fresh Ubuntu VM. Safe to run again: it skips what is already done.
# The CD workflow runs it before every deploy, so a new server only needs SSH access.
set -euo pipefail

if ! command -v docker > /dev/null; then
  curl -fsSL https://get.docker.com | sh
  usermod -aG docker "${SUDO_USER:-$USER}"
fi

if ! command -v fail2ban-client > /dev/null; then
  apt-get update
  apt-get install -y fail2ban
  systemctl enable --now fail2ban
fi

# Only key-based SSH logins
if [ ! -f /etc/ssh/sshd_config.d/10-no-passwords.conf ]; then
  printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\n' > /etc/ssh/sshd_config.d/10-no-passwords.conf
  systemctl reload ssh
fi

# Firewall: SSH, HTTP and HTTPS only
if command -v ufw > /dev/null && ! grep -q "Status: active" <<< "$(ufw status)"; then
  ufw allow OpenSSH
  ufw allow 80/tcp
  ufw allow 443/tcp
  ufw --force enable
fi
