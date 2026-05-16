#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo -- "$0" "$@"
fi

systemctl disable --now thumbwheel-volume-usb.service 2>/dev/null || true
rm -f /etc/systemd/system/thumbwheel-volume-usb.service
rm -f /usr/local/bin/thumbwheel-volume-usb
rm -f /etc/libinput/usb-thumbwheel.quirks
systemctl daemon-reload

echo "removed."
echo "log out and back in (or reboot) for libinput to drop the quirk."
echo "python-evdev was left in place (other things may use it). to remove it:"
echo "  sudo pacman -Rns python-evdev"
