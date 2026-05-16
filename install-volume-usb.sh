#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -ne 0 ]]; then
    exec sudo -- "$0" "$@"
fi

# Dependency: python-evdev (Arch repo)
pacman -S --needed --noconfirm python-evdev

# libinput quirk: stop the compositor receiving REL_HWHEEL from this mouse
# so apps don't side-scroll while the daemon is turning thumb-wheel ticks
# into volume keys. Lives alongside any other *.quirks files in /etc/libinput/.
install -m 644 -o root -g root \
    "$SCRIPT_DIR/usb-thumbwheel.quirks" \
    /etc/libinput/usb-thumbwheel.quirks

install -m 755 -o root -g root \
    "$SCRIPT_DIR/thumbwheel-volume-usb" \
    /usr/local/bin/thumbwheel-volume-usb

install -m 644 -o root -g root \
    "$SCRIPT_DIR/thumbwheel-volume-usb.service" \
    /etc/systemd/system/thumbwheel-volume-usb.service

systemctl daemon-reload
systemctl enable thumbwheel-volume-usb.service
systemctl restart thumbwheel-volume-usb.service

echo "installed and started."
echo "log out and back in (or reboot) so libinput picks up the new quirk."
echo "test:   roll the thumb wheel."
echo "logs:   journalctl -u thumbwheel-volume-usb -f"
echo "status: systemctl status thumbwheel-volume-usb"
