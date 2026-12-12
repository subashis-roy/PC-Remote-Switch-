#!/usr/bin/env bash
# Phase 2 (Option 1): Run every minute via cron on the Docker Ubuntu VM.
# Checks whether the PC answers on a known open TCP port and posts the state to the NodeMCU.
# Do NOT use ICMP ping on Windows (blocked by Windows Firewall by default).
#
# Crontab example (crontab -e):
#   * * * * * /path/to/check-pc-online.sh

set -u

ESP="192.168.X.50"       # UNCONFIRMED: NodeMCU DHCP-reserved LAN IP
PC="192.168.X.20"        # UNCONFIRMED: PC LAN IP
PORT="3389"              # UNCONFIRMED: Open TCP port on PC (e.g. 3389 RDP or 22 SSH)
WEB_USER="admin"
WEB_PASS="REPLACE_WITH_WEB_PASSWORD"

if timeout 3 bash -c "</dev/tcp/${PC}/${PORT}" 2>/dev/null; then
  ACTION="turn_on"
else
  ACTION="turn_off"
fi

curl -s -u "${WEB_USER}:${WEB_PASS}" -X POST "http://${ESP}/switch/pc_online/${ACTION}" >/dev/null
