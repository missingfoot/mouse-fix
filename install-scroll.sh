#!/usr/bin/env bash
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/local-overrides.quirks"
DEST="/etc/libinput/local-overrides.quirks"

if [[ ! -f "$SRC" ]]; then
    echo "error: source file not found: $SRC" >&2
    exit 1
fi

if [[ $EUID -ne 0 ]]; then
    exec sudo -- "$0" "$@"
fi

install -m 644 -o root -g root "$SRC" "$DEST"
echo "installed: $DEST"
echo "log out and back in (or reboot) for libinput to pick up the new quirk."
