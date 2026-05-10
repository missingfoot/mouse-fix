#!/usr/bin/env bash
set -euo pipefail

DEST="/etc/libinput/local-overrides.quirks"

if [[ $EUID -ne 0 ]]; then
    exec sudo -- "$0" "$@"
fi

if [[ ! -e "$DEST" ]]; then
    echo "nothing to do: $DEST not present"
    exit 0
fi

rm -f "$DEST"
echo "removed: $DEST"
echo "log out and back in (or reboot) for libinput to drop the quirk."
