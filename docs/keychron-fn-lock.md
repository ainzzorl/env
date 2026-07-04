# Keychron V6 Max — Fn-Lock the Function Row

_Last documented: 2026-07-04_

Make the top-row keys act as their **media/brightness** functions by default,
without holding `Fn` — e.g. tapping `F8` sends Play/Pause instead of F8.

This is done at the OS level with a **udev hwdb** rule (no daemon, no extra
packages, persistent across reboots, works under Wayland). It remaps evdev
scancodes for this specific keyboard.

> Scope: this only affects the machine it's installed on. Plug the keyboard
> into another computer and the keys are plain F-keys again. For a fix that
> travels with the keyboard, remap the base layer in the
> [Keychron Launcher](https://launcher.keychron.com) instead (browser/WebHID,
> writes to the keyboard's firmware).

## Environment

| Item | Value |
|------|-------|
| Session type | **Wayland** |
| Desktop | GNOME |
| Keyboard | Keychron V6 Max, USB ID `3434:0960`, bus 0003 |
| Interfaces | Two keyboard event devices (`event-kbd`, `if02-event-kbd`) — the wildcard match covers both |
| Rule file | `/etc/udev/hwdb.d/61-keychron-v6max.hwdb` |
| Source copy | `~/env/keychron-f8-playpause.hwdb` (kept in this repo) |

## What gets remapped

| Key | Now sends | Key | Now sends |
|-----|-----------|-----|-----------|
| F1  | brightness down | F8  | play/pause |
| F2  | brightness up   | F9  | next track |
| F7  | previous track  | F10 | mute |
|     |                 | F11 | volume down |
|     |                 | F12 | volume up |

F3–F6 are left as normal F-keys (their Keychron legends are macOS-specific —
Mission Control, Launchpad, etc. — with no clean GNOME equivalent).

## Setting this up on a new machine

Assumes Fedora + GNOME + Wayland, same keyboard.

### 1. Install the rule
```sh
sudo cp ~/env/keychron-f8-playpause.hwdb /etc/udev/hwdb.d/61-keychron-v6max.hwdb
sudo systemd-hwdb update
sudo udevadm trigger
```

### 2. Replug the keyboard
Unplug and reconnect the USB cable (a reboot works too). libinput reads the
key map at device-add, so `udevadm trigger` alone often isn't enough — the
reconnect is what applies it.

### 3. Test
Tap `F8` → music pauses/resumes. Try the volume and brightness keys too.

## The rule file

`~/env/keychron-f8-playpause.hwdb`:

```
# Keychron V6 Max (3434:0960): lock the function-row media/brightness keys
# so they act as their secondary functions without holding Fn.
# Match covers both keyboard interfaces (event-kbd and if02-event-kbd).
# Scancodes are USB-HID usage IDs: F1=0x3a ... F12=0x45.
evdev:input:b0003v3434p0960*
 KEYBOARD_KEY_7003a=brightnessdown
 KEYBOARD_KEY_7003b=brightnessup
 KEYBOARD_KEY_70040=previoussong
 KEYBOARD_KEY_70041=playpause
 KEYBOARD_KEY_70042=nextsong
 KEYBOARD_KEY_70043=mute
 KEYBOARD_KEY_70044=volumedown
 KEYBOARD_KEY_70045=volumeup
```

**Scancode reference** (USB-HID usage ID, page 0x07):

| Key | HID | hwdb scancode | | Key | HID | hwdb scancode |
|-----|-----|---------------|-|-----|-----|---------------|
| F1  | 0x3a | `7003a` | | F7  | 0x40 | `70040` |
| F2  | 0x3b | `7003b` | | F8  | 0x41 | `70041` |
| F3  | 0x3c | `7003c` | | F9  | 0x42 | `70042` |
| F4  | 0x3d | `7003d` | | F10 | 0x43 | `70043` |
| F5  | 0x3e | `7003e` | | F11 | 0x44 | `70044` |
| F6  | 0x3f | `7003f` | | F12 | 0x45 | `70045` |

Target values are lowercase `KEY_*` names without the prefix (e.g.
`KEY_PLAYPAUSE` → `playpause`). The hwdb match string comes from the device's
sysfs modalias:
```sh
node=$(basename "$(readlink -f /dev/input/by-id/usb-Keychron_Keychron_V6_Max-event-kbd)")
cat /sys/class/input/$node/device/modalias
# input:b0003v3434p0960e0111-...  -> match evdev:input:b0003v3434p0960*
```

## Undo

```sh
sudo rm /etc/udev/hwdb.d/61-keychron-v6max.hwdb
sudo systemd-hwdb update
```
Then replug the keyboard.

## Troubleshooting

- **A key still types its F-number after replugging** — its firmware reports a
  non-standard scancode. Capture the real one, then fix the rule:
  ```sh
  sudo evtest /dev/input/event1   # press the key, read the MSC_SCAN value
  ```
  (Use the `event*` node behind `usb-Keychron_Keychron_V6_Max-event-kbd`.)
- **Brightness keys (F1/F2) do nothing** — expected on a desktop with an
  external monitor; the OS usually can't drive external-display brightness
  from the keyboard. Media/volume keys are unaffected.
- **hwdb fails silently** on a wrong scancode or malformed line — continuation
  lines must begin with a single leading space.
