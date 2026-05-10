# mouse-fix

A libinput quirk that fixes scroll-wheel behavior on the **Logitech MX Master 3S
(Bluetooth)** in apps that miscount hi-resolution scroll events — most notably
[nomacs](https://nomacs.org/), where one notch of the wheel was advancing many
images at once.

## The problem

Modern wheel mice send two parallel event streams:

- **`REL_WHEEL` / `REL_HWHEEL`** — legacy "one notch = ±1" tick events.
- **`REL_WHEEL_HI_RES` / `REL_HWHEEL_HI_RES`** — high-resolution fragment
  events that report movement in 1/120ths of a notch (`value120`). A full notch
  shows up as `±120`, but you also get many smaller fragments in between for
  smooth/sub-pixel scrolling.

Apps are supposed to either consume the hi-res stream and divide by 120, or
consume the legacy stream and ignore the hi-res one. Some apps (nomacs being
the trigger here) instead count *each hi-res fragment* as a tick, so a single
physical notch on the MX Master 3S — which emits a long burst of fragments —
fires the action many times.

## The fix

`local-overrides.quirks` is a libinput device-quirk file that matches the
MX Master 3S over Bluetooth (vendor `046D`, product `B034`) and tells libinput
to suppress the `REL_WHEEL_HI_RES` and `REL_HWHEEL_HI_RES` event codes for that
device only. The legacy `REL_WHEEL` / `REL_HWHEEL` ticks still come through, so
scrolling works — it just falls back to whole-line steps.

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

The file lives at `/etc/libinput/local-overrides.quirks`; libinput reads
everything in that directory at startup (technically, when each device is
opened). Putting it under `/etc/` rather than `/usr/share/libinput/` means
package updates can't overwrite it.

## Trade-off

Smooth/sub-pixel scrolling on this mouse becomes line-by-line. Other input
devices are untouched. To get smooth scrolling back, uninstall.

## Install

```sh
./install.sh
```

The script re-execs itself under `sudo` if needed and runs:

```sh
sudo install -m 644 -o root -g root local-overrides.quirks /etc/libinput/local-overrides.quirks
```

Then **log out and back in** (or reboot). libinput re-reads quirks when each
device is opened, so existing sessions will keep using the old behavior until
the device is re-initialized — easiest way is a fresh login.

## Uninstall

```sh
./uninstall.sh
```

Equivalent to:

```sh
sudo rm /etc/libinput/local-overrides.quirks
```

Then log out and back in.

## Manual install (no script)

```sh
sudo install -m 644 -o root -g root \
    local-overrides.quirks \
    /etc/libinput/local-overrides.quirks
```

`install` is a coreutils tool that copies + sets ownership + sets mode in one
atomic step. `cp` followed by `chown` and `chmod` is equivalent.

## Verifying it worked

Find the mouse's event device node:

```sh
libinput list-devices | grep -A1 'MX Master'
```

Then ask libinput which quirks apply to it:

```sh
sudo libinput quirks list /dev/input/event<N>
```

You should see the `[Logitech MX Master 3S (Bluetooth B034)]` section listed.

To watch the actual event stream and confirm the hi-res codes are gone:

```sh
sudo libinput debug-events --device /dev/input/event<N>
```

Scroll the wheel — you should see `POINTER_SCROLL_WHEEL` events with discrete
values only, no fractional values from the hi-res axis.

## Hardware identifiers (for reference)

- Logitech MX Master 3S, Bluetooth: vendor `0x046D`, product `0xB034`
- The USB-receiver (Logi Bolt / Unifying) variant has a *different* product ID;
  this quirk does not match it. If you switch the mouse to the receiver and
  hit the same problem, run `libinput list-devices`, grab the new vendor/product
  pair, and add a second section to `local-overrides.quirks`.
