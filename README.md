# mouse-fix

Two small fixes / customizations for the **Logitech MX Master 3S
(Bluetooth)** on Linux:

1. **Scroll fix** — make apps that miscount hi-resolution scroll events
   (notably [nomacs](https://nomacs.org/)) advance one image per detent
   instead of many.
2. **Thumb-wheel → volume** — turn the side thumb wheel into a system
   volume control, instead of leaving it as plain horizontal scroll.

Each fix is independent. Install only what you need.

---

## Fix 1: Scroll fix (libinput quirk)

### The problem

Modern wheel mice send two parallel scroll streams:

- **`REL_WHEEL` / `REL_HWHEEL`** — legacy "one notch = ±1" tick events.
- **`REL_WHEEL_HI_RES` / `REL_HWHEEL_HI_RES`** — high-resolution
  fragment events that report movement in 1/120ths of a notch
  (`value120`). One full notch = `±120`, with smaller fragments in
  between for smooth/sub-pixel scrolling.

Apps are supposed to either consume the hi-res stream and divide by
120, or consume the legacy stream. Some apps (nomacs being the trigger
here) instead count *each hi-res fragment* as a tick, so a single
physical notch on the MX Master 3S — which emits a long burst of
fragments — fires the action many times.

### The fix

`local-overrides.quirks` is a libinput device-quirk file that matches
the MX Master 3S over Bluetooth (vendor `046D`, product `B034`) and
tells libinput to suppress the `REL_WHEEL_HI_RES` and
`REL_HWHEEL_HI_RES` event codes for that device only. The legacy
`REL_WHEEL` / `REL_HWHEEL` ticks still come through, so scrolling works
— it just falls back to whole-line steps.

```ini
[Logitech MX Master 3S (Bluetooth B034)]
MatchVendor=0x046D
MatchProduct=0xB034
MatchUdevType=mouse
AttrEventCode=-REL_WHEEL_HI_RES;-REL_HWHEEL_HI_RES
```

What each line does:

| Line | Meaning |
|---|---|
| `[Logitech MX Master 3S (Bluetooth B034)]` | Section name. Cosmetic, but must be unique within the file. |
| `MatchVendor=0x046D` | Only apply to devices whose USB/HID vendor ID is Logitech. |
| `MatchProduct=0xB034` | Only apply to the Bluetooth-paired MX Master 3S. The USB-receiver variant has a different PID and is not affected. |
| `MatchUdevType=mouse` | Only the mouse interface of the device, not any companion HID interfaces. |
| `AttrEventCode=-REL_WHEEL_HI_RES;-REL_HWHEEL_HI_RES` | The leading `-` means *remove* these event codes from the device. Semicolons separate multiple codes. |

The file lives at `/etc/libinput/local-overrides.quirks`; libinput
re-reads quirks when each device is opened. Putting it under `/etc/`
rather than `/usr/share/libinput/` means package updates can't
overwrite it.

### Trade-off

Smooth/sub-pixel scrolling on this mouse becomes line-by-line. Other
input devices are untouched. To get smooth scrolling back, uninstall.

### Install / uninstall

```sh
./install-scroll.sh        # copy quirk to /etc/libinput/, set 644 root:root
./uninstall-scroll.sh      # remove it
```

Then **log out and back in** (or reboot) so libinput re-opens the
device with the new quirks. The script just re-execs itself under
`sudo`; equivalent manual command:

```sh
sudo install -m 644 -o root -g root \
    local-overrides.quirks \
    /etc/libinput/local-overrides.quirks
```

### Verifying it worked

```sh
libinput list-devices | grep -A1 'MX Master'
sudo libinput quirks list /dev/input/event<N>
```

You should see the `[Logitech MX Master 3S (Bluetooth B034)]` section
listed against the device.

To watch the actual event stream:

```sh
sudo libinput debug-events --device /dev/input/event<N>
```

Scroll the wheel — you should see only discrete `POINTER_SCROLL_WHEEL`
ticks, no fractional values from the hi-res axis.

---

## Fix 2: Thumb wheel → volume

### What it does

By default the side thumb wheel emits horizontal scroll events. This
fix runs a small daemon that watches for those events and synthesizes
`XF86AudioRaiseVolume` / `XF86AudioLowerVolume` keypresses through a
uinput virtual keyboard — exactly the keys a multimedia keyboard would
send. Your desktop catches them with its normal volume-key handling
(volume OSD, configured step size, mute behavior, etc.).

Roll the thumb wheel up → volume up. Roll down → volume down. One
detent = one keypress.

### How it works

`thumbwheel-volume` is a ~50-line Python script using the
[`python-evdev`](https://python-evdev.readthedocs.io/) library:

1. Scans `/dev/input/event*` for the MX Master 3S mouse interface
   (vendor `0x046D`, product `0xB034`, capability `REL_HWHEEL`).
2. Creates a uinput virtual keyboard that can emit
   `KEY_VOLUMEUP` / `KEY_VOLUMEDOWN`.
3. Listens for `REL_HWHEEL` events. On each `±1` tick, taps the
   corresponding volume key.
4. If the mouse disconnects (Bluetooth idle), waits and reattaches.

`thumbwheel-volume.service` is a systemd system service that runs the
daemon as root. Running as a system service avoids needing to mess
with group membership (`/dev/input/event*` and `/dev/uinput` are both
root-only by default), and the synthetic keys are visible to all
sessions just like a real keyboard.

### Why this approach over alternatives

- **`logiops`** speaks Logitech's HID++ protocol directly and can
  rebind the thumb wheel inside the mouse's firmware. Powerful, but
  not in the official Arch repos, and its Bluetooth support for the
  MX Master 3S thumb wheel is historically patchy.
- **Solaar** does similar via a GUI rule system, but the rules are
  fragile.
- **`input-remapper`** works, but adds another GUI/daemon for a
  one-mouse use case.
- **Compositor binding** (KDE / Hyprland / etc.) — most compositors
  don't expose horizontal scroll as a bindable event, and the ones
  that do still need a custom action to call `wpctl`/`pactl`.

A small evdev → uinput shim is the smallest thing that works
everywhere on this hardware regardless of connection type or desktop.

### Install / uninstall

```sh
./install-volume.sh        # installs python-evdev, the script, the service; enables it
./uninstall-volume.sh      # disables service, removes script + unit
```

`install-volume.sh` does:

1. `sudo pacman -S --needed python-evdev`
2. Copies `thumbwheel-volume` to `/usr/local/bin/` (mode 755, root)
3. Copies `thumbwheel-volume.service` to `/etc/systemd/system/`
4. `systemctl daemon-reload && systemctl enable --now thumbwheel-volume`

No reboot or re-login needed; rolling the thumb wheel should work
immediately once the daemon reports the device.

### Diagnostics

```sh
systemctl status thumbwheel-volume
journalctl -u thumbwheel-volume -f       # follow logs as you roll the wheel
```

The daemon logs when it finds the device, when it disconnects, and any
errors. If it can't find the mouse, it retries every 2 seconds — that
covers Bluetooth devices that connect after boot or wake from sleep.

If KDE doesn't react to the synthetic volume keys, check that the
service is actually running and that your real keyboard's volume keys
work — both go through the same code path.

---

## Hardware identifiers (for reference)

- Logitech MX Master 3S, Bluetooth: vendor `0x046D`, product `0xB034`.
- The USB-receiver (Logi Bolt / Unifying) variant has a *different*
  product ID; neither fix matches it as written. If you switch the
  mouse to the receiver and want either fix, run
  `libinput list-devices`, grab the new vendor/product pair, and
  update both the quirk file and the constants in `thumbwheel-volume`.
