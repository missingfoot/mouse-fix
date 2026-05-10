#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo -- "$0" "$@"
fi

systemctl disable --now thumbwheel-volume.service 2>/dev/null || true
rm -f /etc/systemd/system/thumbwheel-volume.service
rm -f /usr/local/bin/thumbwheel-volume
systemctl daemon-reload

echo "removed."
echo "python-evdev was left in place (other things may use it). to remove it:"
echo "  sudo pacman -Rns python-evdev"
