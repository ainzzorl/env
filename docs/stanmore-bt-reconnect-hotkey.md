# Marshall Stanmore II — One-Key Bluetooth Reconnect

_Last documented: 2026-07-04_

The Stanmore II drops its Bluetooth link after a stretch of **silence** — this is
the speaker's built-in idle auto-standby (it powers its radio down to save
energy), not a Linux/adapter fault. There's no user setting to disable it on the
Stanmore II. Rather than fight it, this setup binds a **hotkey** (the "square"
button on the Keychron V6 Max) to a script that reconnects the speaker on demand.

> Why not a keepalive stream? Continuously playing near-silent audio keeps the
> speaker awake but is always-on and can add a faint hiss. The hotkey keeps the
> speaker free to sleep and reconnects in ~1s with one keypress.

## Environment

| Item | Value |
|------|-------|
| Session type | **Wayland** |
| Desktop | GNOME (uses `gsettings` media-keys custom shortcuts) |
| Speaker | Marshall STANMORE II, MAC `54:B7:E5:AC:38:15` |
| PipeWire node name | `bluez_output.54_B7_E5_AC_38_15.1` (stable, derived from MAC) |
| BT adapter | MediaTek MT7925 (`mt7925e`; BT on USB `0e8d:0717`) |
| Script | `~/env/bt-stanmore-connect.sh` (kept in this repo) |
| Hotkey | Keychron V6 Max "square" key → emits keysym `Launch6` |
| GNOME shortcut | `custom1` under media-keys custom-keybindings |

## How it works

The square key is bound, via a GNOME custom shortcut, to
`~/env/bt-stanmore-connect.sh`. The script:

1. Exits early if the speaker is already connected.
2. Runs `bluetoothctl connect <MAC>`.
3. If that fails with the half-open "resource busy" state (seen after an
   abrupt standby drop), it does `disconnect` → wait 2s → `connect` once more.
4. Reports each outcome with a `notify-send` desktop popup.

The speaker is already **paired and trusted**, so a plain `connect` is all that's
needed — no re-pairing.

## Setting this up on a new machine

Assumes Fedora + GNOME + Wayland, speaker already paired & trusted.

### 1. Install the script
It lives in this repo at `~/env/bt-stanmore-connect.sh`. Make sure it's
executable:
```sh
chmod +x ~/env/bt-stanmore-connect.sh
```
If the speaker's MAC differs, edit the `MAC=` line (find it with
`bluetoothctl devices`).

### 2. Create the GNOME custom shortcut
```sh
SCHEMA="org.gnome.settings-daemon.plugins.media-keys"
BASE="/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings"

# Append custom1 to the existing list (preserve any existing entries!)
gsettings set $SCHEMA custom-keybindings \
  "['$BASE/custom0/', '$BASE/custom1/']"

KB="${SCHEMA}.custom-keybinding:$BASE/custom1/"
gsettings set "$KB" name    'Connect Stanmore II'
gsettings set "$KB" command "$HOME/env/bt-stanmore-connect.sh"
```
> Check the current list first with `gsettings get $SCHEMA custom-keybindings`
> and use the next free `customN` slot so you don't clobber existing shortcuts.

### 3. Bind the key
Easiest via GUI so GNOME captures the exact keysym:
**Settings → Keyboard → View and Customize Shortcuts → Custom Shortcuts →
"Connect Stanmore II" → Set Shortcut → press the square button.**

Or set it directly if you know the keysym (the square key on this keyboard
emits `Launch6`):
```sh
gsettings set "$KB" binding 'Launch6'
```

### 4. Test
Let the speaker sit idle until it drops, then press the square button. It should
reconnect within ~1s and show a "Connected ✓" notification.

## The script

`~/env/bt-stanmore-connect.sh`:

```sh
#!/usr/bin/env bash
# Reconnect the Marshall Stanmore II. Intended to be bound to a hotkey.
MAC="54:B7:E5:AC:38:15"
NAME="STANMORE II"

notify() { command -v notify-send >/dev/null 2>&1 && notify-send -a "Bluetooth" -t 3000 "$1" "$2"; }

connected() { bluetoothctl info "$MAC" 2>/dev/null | grep -q "Connected: yes"; }

if connected; then
  notify "$NAME" "Already connected"
  exit 0
fi

notify "$NAME" "Connecting…"
bluetoothctl connect "$MAC" >/dev/null 2>&1
if connected; then
  notify "$NAME" "Connected ✓"
  exit 0
fi

# Stale/half-open state (the "resource busy" we saw in the logs) — reset and retry once.
bluetoothctl disconnect "$MAC" >/dev/null 2>&1
sleep 2
bluetoothctl connect "$MAC" >/dev/null 2>&1
if connected; then
  notify "$NAME" "Connected ✓"
else
  notify "$NAME" "Failed to connect — check the speaker is powered on"
fi
```

## Undo

```sh
# Remove the shortcut: drop custom1 from the list, then reset its keys
gsettings reset-recursively \
  org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom1/
gsettings set org.gnome.settings-daemon.plugins.media-keys custom-keybindings \
  "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/']"
rm ~/env/bt-stanmore-connect.sh
```

## Notes & troubleshooting

- **`notify-send` missing** → no popups (script still works). Install with
  `sudo dnf install libnotify`.
- **Square key not captured by the GNOME GUI** → find its keysym by running
  `sudo libinput debug-events --show-keycodes`, press the key, then map the
  reported `KEY_*` to an X keysym and set `binding` directly. On this keyboard
  the square key already emits `Launch6` (the guake toggle uses `Launch7`); both
  are remaps done in the keyboard firmware / Keychron Launcher.
- **Diagnosing whether a drop is standby vs. adapter fault** — capture the HCI
  reason with `sudo btmon | grep -A2 -iE "disconn"`. `Remote User Terminated
  Connection (0x13)` = speaker chose to disconnect (idle standby, what we have
  here). `Connection Timeout (0x08)` = RF/link loss (interference/range).

### Things that did NOT fix it (ruled out)

Documented so we don't re-try them:

- **USB autosuspend** off for the adapter (`power/control=on`, udev rule) — no
  effect.
- **WirePlumber `session.suspend-timeout-seconds = 0`** on bluez outputs — keeps
  the transport open but the speaker still sees digital silence and standby's
  anyway. A leftover config from this attempt may still exist at
  `~/.config/wireplumber/wireplumber.conf.d/51-disable-bluez-suspend.conf`;
  it's harmless but unnecessary — remove it if you want a clean setup.
- **Kernel/firmware updates** (now on 7.0.x + current `linux-firmware`) — the
  drops predate and postdate the update; it's speaker-side standby, not a driver
  bug. The `ACL packet for unknown connection handle` kernel messages are noise
  around the reconnect, not the cause.
