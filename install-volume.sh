#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -ne 0 ]]; then
    exec sudo -- "$0" "$@"
fi

# Dependency: python-evdev (Arch repo)
pacman -S --needed --noconfirm python-evdev

install -m 755 -o root -g root \
    "$SCRIPT_DIR/thumbwheel-volume" \
    /usr/local/bin/thumbwheel-volume

install -m 644 -o root -g root \
    "$SCRIPT_DIR/thumbwheel-volume.service" \
    /etc/systemd/system/thumbwheel-volume.service

systemctl daemon-reload
systemctl enable thumbwheel-volume.service
systemctl restart thumbwheel-volume.service

echo "installed and started."
echo "test:   roll the thumb wheel."
echo "logs:   journalctl -u thumbwheel-volume -f"
echo "status: systemctl status thumbwheel-volume"
