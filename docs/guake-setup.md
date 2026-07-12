# Guake Setup on This Machine

_Last documented: 2026-07-12_

Quake-style drop-down terminal (hide/show on a hotkey).

## Environment

| Item | Value |
|------|-------|
| Session type | **Wayland** |
| Desktop | GNOME |
| Guake version | 3.7.0 (VTE 0.82.3, GTK 3.24.52) |
| Binary | `/usr/bin/guake`, toggle helper `/usr/bin/guake-toggle` |
| Config dir | `~/.config/guake/` (`session.json` holds tab/session state) |

## Setting this up on a new machine

Assumes Fedora + GNOME. Adjust the hotkey key (`Launch7`) to whatever you want.

### 1. Install Guake
```sh
sudo dnf install -y guake
```

### 2. Start it once (so it's running for the toggle to reach)
```sh
guake &
```
> On Wayland, Guake's own hotkey binding fails ("A problem occurred when binding
> the … key") — that's expected. We use a GNOME custom shortcut instead (next
> step). In Guake Preferences → Keyboard shortcuts, leave "Toggle Guake
> visibility" disabled so it doesn't conflict.

### 3. Create the GNOME custom shortcut → `guake-toggle`
This is the whole hotkey setup, done from the CLI so it's reproducible:
```sh
key=Launch7   # change to e.g. F12, or '<Ctrl><Alt>grave'

base=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/
schema=org.gnome.settings-daemon.plugins.media-keys

# register the custom0 slot (append if you already have custom bindings)
gsettings set $schema custom-keybindings "['$base']"

# fill it in — command MUST be exactly 'guake-toggle'
gsettings set $schema.custom-keybinding:$base name    'guake-toggle'
gsettings set $schema.custom-keybinding:$base command 'guake-toggle'
gsettings set $schema.custom-keybinding:$base binding "$key"
```
Test: press the key, or run `guake-toggle` manually — both should show/hide Guake.

> If you already have other custom shortcuts, don't overwrite the
> `custom-keybindings` list — append `custom1`, `custom2`, … instead of
> replacing `['...custom0/']`. Check first with:
> `gsettings get $schema custom-keybindings`

### 4. Geometry: pin to the top, full width
```sh
gsettings set guake.general window-valignment 0    # 0 = top
gsettings set guake.general window-halignment 0
gsettings set guake.general window-width  100      # % of screen width
gsettings set guake.general window-height 50       # % of screen height
```

### 4b. Which monitor
Guake opens on the monitor given by `display-n` (0-indexed GDK monitor):
```sh
gsettings set guake.general mouse-display false    # do NOT follow the mouse (see note)
gsettings set guake.general display-n 0            # 0 = right/primary HDMI-1, 1 = left DP-3
```
> **"Follow the mouse" does not work on this machine.** Guake has a
> `mouse-display true` option ("appear on the mouse display"), but it relies on an
> X11 global-pointer query that is **frozen under Wayland/XWayland** — see the
> [follow-the-mouse section](#follow-the-mouse-why-it-doesnt-work) below. Leave it
> `false` and pin a monitor with `display-n`.

### 5. (Wayland only) make top-positioning actually work
On Wayland, step 4 is ignored and the window appears **centered**, because a
Wayland client cannot set its own position (details in the
[positioning section](#window-positioning-the-wayland-catch--fix) below).
Running Guake through **XWayland** restores positioning:
```sh
GDK_BACKEND=x11 guake &
```
Make it permanent with an autostart entry that always uses the X11 backend (this
also handles "start at login"). **Name the file `guake-xwayland.desktop`, NOT
`guake.desktop`** — Guake owns the filename `guake.desktop` and will delete or
overwrite it (see the [autostart gotcha](#gotcha-guake-deletes-its-own-autostart-file) below):
```sh
mkdir -p ~/.config/autostart
cat > ~/.config/autostart/guake-xwayland.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Guake Terminal (XWayland)
Comment=Drop-down terminal; forced onto XWayland so top-of-screen positioning works on Wayland
Exec=env GDK_BACKEND=x11 /usr/bin/guake
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
```
> **Do NOT** enable Guake Preferences → "Start Guake at login" as an alternative.
> That writes Guake's *own* `~/.config/autostart/guake.desktop` from a packaged
> template whose line is a plain `Exec=guake` (no `GDK_BACKEND=x11`) — so it would
> start centered on Wayland, the very bug we're avoiding. Keep `start-at-login`
> **off** and rely on our own `guake-xwayland.desktop`.
> On an X11 (GNOME on Xorg) session none of step 5 is needed — Guake positions
> itself natively and even its built-in hotkey works. This is only required on
> Wayland.

---

## Hotkey (working & persistent)

Guake's **built-in** global hotkey does **not** work on this machine. Guake binds
its hotkey via `libkeybinder`, which only works under X11; on Wayland the grab
fails with:

> A problem occurred when binding the F12 key.

Instead the toggle is wired through a **GNOME custom shortcut**, which works fine
on Wayland because GNOME owns the keybind and just runs a command.

Stored under
`org.gnome.settings-daemon.plugins.media-keys.custom-keybinding` → `custom0`:

| Field | Value |
|-------|-------|
| name | `guake-toggle` |
| command | `guake-toggle` |
| binding | `Launch7` |

Pressing the **Launch7** key runs `guake-toggle`, which talks to the running
Guake instance over D-Bus to show/hide it.

> **Gotcha that bit us:** the `command` field was originally a typo,
> `guake-togglex`, so the key did nothing while running `guake-toggle` by hand
> worked. If the hotkey ever silently stops working, re-check this field first:
> ```sh
> base=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/
> gsettings get org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$base command
> ```

Guake's own internal toggle shortcut should be left disabled (Guake Preferences →
Keyboard shortcuts) so it doesn't conflict.

## Window geometry (Guake preferences)

Stored in the `guake.general` gsettings schema:

| Key | Value | Meaning |
|-----|-------|---------|
| `window-valignment` | `0` | `ALIGN_TOP` (0 = top, 1 = bottom) — want top |
| `window-halignment` | `0` | left/horizontal align |
| `window-height` | `50` | 50% of screen height |
| `window-width` | `100` | 100% of screen width |
| `window-vertical-displacement` | `0` | |
| `window-horizontal-displacement` | `0` | |
| `mouse-display` | `false` | "Appear on the mouse display" — **broken under XWayland, left off** (see below) |
| `display-n` | `0` | Fixed monitor: `0` = right/primary HDMI-1 (`+1920`), `1` = left DP-3 (`+0`) |

Read/change, e.g.:
```sh
gsettings get guake.general window-valignment
gsettings set guake.general window-valignment 0   # top
```

Displays: dual 1920x1080 — `DP-3` at `+0+0`, `HDMI-1` (primary) at `+1920+0`.

## Window positioning: the Wayland catch & fix

**Symptom:** `window-valignment` is `0` (top), but under a normal Wayland launch
Guake renders **in the middle of the screen**.

**Root cause:** Guake positions itself by calling `gtk_window_move(x, y)`
(`guake_app.py`, ~line 674; target computed by
`RectCalculator.set_final_window_rect` in `utils.py`). On **Wayland a client
cannot set its own window position** — `gtk_window_move()` is a no-op — so the
compositor centers the window and ignores Guake's requested top coordinate. This
is a fundamental Wayland limitation, not a misconfiguration.

**Fix (in place on this machine):** run Guake through **XWayland** by forcing the
X11 GDK backend with `GDK_BACKEND=x11`. Under XWayland `gtk_window_move()` works
and Guake snaps to the top. This is wired in permanently via the
[autostart entry](#autostart) below.

**Verified 2026-07-04:** with `GDK_BACKEND=x11`, Guake registers as an XWayland
client (`WM_CLASS = "guake"`, present in `_NET_CLIENT_LIST`) and its window sits
at **`(0,0)`, size `1920x540`** on the left monitor (full width, 50% height) —
i.e. top-aligned. Without the env var it is a native Wayland client and gets
centered.

How it was checked (no `wmctrl`/`xdotool`/`xwininfo` installed — used GDK to read
the foreign X window):
```sh
export DISPLAY=:0 GDK_BACKEND=x11
python3 - <<'PY'
import gi; gi.require_version('Gdk','3.0'); gi.require_version('GdkX11','3.0')
from gi.repository import Gdk, GdkX11
disp = Gdk.Display.get_default()          # -> X11Display when backend is x11
# find guake's window id from: xprop -root _NET_CLIENT_LIST ; xprop -id <id> WM_CLASS
w = GdkX11.X11Window.foreign_new_for_display(disp, 0x160000b)
print(w.get_root_origin(), w.get_width(), w.get_height())
PY
```

**Alternative:** log into a **GNOME on Xorg** session, where Guake's native
behavior (positioning *and* its built-in hotkey) works without any of this.
Fedora has been phasing out the Xorg GNOME session, so it may not be installed —
which is why the XWayland approach is used here.

## Follow-the-mouse: why it doesn't work

Guake has a `mouse-display` option ("Appear on the mouse display. This overrides
any setting in display_n.") that's supposed to drop the terminal down on whichever
monitor the pointer is currently on. **It does not work on this machine and is
left `false`.**

**Root cause:** `RectCalculator.get_final_window_monitor` (`utils.py`, ~line 283)
picks the monitor with
`screen.get_root_window().get_pointer()` → `get_monitor_at_point(x, y)`. That is an
**X11 global-pointer query**, and because Guake runs under **XWayland** (required
for positioning, see above), the query only returns a live coordinate while the
pointer is over an XWayland surface. Whenever the pointer is over a **native
Wayland** window (GNOME Shell, most apps), XWayland stops receiving motion events
and `get_pointer()` returns the **last position the pointer had over an X surface**
— it's frozen. So Guake always resolves to the same monitor regardless of where
the mouse actually is.

**Verified 2026-07-04:** polling `get_pointer()` under `GDK_BACKEND=x11`, the
value tracks fine while the mouse moves **within the right screen** (where the
XWayland windows are — x swept 1920→3500), but the instant the mouse crosses to
the **left screen** the coordinate **freezes at the ~1920 monitor boundary** and
`get_monitor_at_point` never returns monitor 1. I.e. it only tracks over XWayland
surfaces and dies over native Wayland windows (which is the whole other monitor).
Reproduce:
```sh
export DISPLAY=:0 GDK_BACKEND=x11
python3 - <<'PY'
import gi, time; gi.require_version('Gdk','3.0')
from gi.repository import Gdk
import warnings; warnings.filterwarnings('ignore')
screen = Gdk.Display.get_default().get_default_screen()
root = screen.get_root_window()
for _ in range(30):
    _, x, y, _ = root.get_pointer()
    print(x, y, "-> monitor", screen.get_monitor_at_point(x, y)); time.sleep(0.5)
PY
```
This is the same class of Wayland limitation as the positioning problem: a client
cannot get the global pointer, and XWayland only bridges it while over X windows.
It would only work in a real **GNOME on Xorg** session. Truly following the mouse
under Wayland would require a GNOME Shell extension to export the pointer over
D-Bus plus a wrapper that sets `display-n` before each toggle — not worth it, so
the monitor is simply pinned via `display-n`.

## Autostart

**Configured** at `~/.config/autostart/guake-xwayland.desktop` (re-created
2026-07-12 with the corrected filename — see the gotcha below):

```ini
[Desktop Entry]
Type=Application
Name=Guake Terminal (XWayland)
Comment=Drop-down terminal; forced onto XWayland so top-of-screen positioning works on Wayland
Exec=env GDK_BACKEND=x11 /usr/bin/guake
Terminal=false
X-GNOME-Autostart-enabled=true
```

This starts Guake at every GNOME login **under XWayland**, so top-positioning
works from boot with no manual step. The exact `Exec` line was verified to
produce a top-aligned XWayland window (see above).

### Gotcha: Guake deletes its own autostart file

**The autostart file must NOT be named `guake.desktop`.** Guake manages that exact
filename itself, keyed off its `start-at-login` preference. On **every startup**,
`guake/prefs.py:refresh_user_start()` runs:

- `start-at-login = true` → **copies** `/usr/share/guake/autostart-guake.desktop`
  over `~/.config/autostart/guake.desktop` (plain `Exec=guake`, no XWayland).
- `start-at-login = false` → **deletes** `~/.config/autostart/guake.desktop`.

Since we keep `start-at-login` **off** (its template doesn't force XWayland), any
file we place at `~/.config/autostart/guake.desktop` is **deleted the next time
Guake starts**. That is exactly what happened: an earlier `guake.desktop` was
created, then silently removed when Guake was next launched, so it never
autostarted and — when launched by hand with a bare `guake` — came up centered.

**Fix:** name our entry `guake-xwayland.desktop`. Guake only ever touches
`guake.desktop`, so a differently-named file is invisible to it and survives.
Verified 2026-07-12: `guake-xwayland.desktop` persists across a `guake -q; guake`
restart, whereas `guake.desktop` is removed by it.

> **Manual launches:** Guake is single-instance, so if it's already running (from
> autostart) a bare `guake` just reaches the existing XWayland instance. But if
> you kill it and relaunch with a plain `guake`, you'll get a **Wayland**
> instance again (centered). Always relaunch with `GDK_BACKEND=x11 guake` — or
> just log out/in to let autostart do it. Consider a shell alias:
> `alias guake='GDK_BACKEND=x11 guake'`.

> Before this was set up, nothing autostarted Guake — it was launched manually
> from a terminal.

## Quick reference

```sh
# Toggle show/hide (what the Launch7 hotkey runs)
guake-toggle

# Launch under XWayland so top-positioning works (this is what autostart does)
GDK_BACKEND=x11 guake &

# Quit guake cleanly (do NOT `pkill -f guake` — the pattern can match the very
# shell running the command and kill it). Guake has a built-in quit flag:
guake -q

# Restart under XWayland:
guake -q; GDK_BACKEND=x11 guake &
```

## Summary of current state (2026-07-04)

- **Hotkey:** `Launch7` → GNOME custom shortcut `custom0` → `guake-toggle`. Working.
- **Positioning:** top / full-width / 50% height, working via **XWayland**
  (`GDK_BACKEND=x11`). Verified window at `(0,0)`.
- **Monitor:** pinned to the right/primary HDMI-1 screen (`mouse-display false`,
  `display-n 0`). Follow-the-mouse (`mouse-display true`) is **broken under
  XWayland** — see the follow-the-mouse section.
- **Autostart:** `~/.config/autostart/guake-xwayland.desktop` launches it under
  XWayland at every login. Named `-xwayland` (not `guake.desktop`) so Guake's own
  `start-at-login` logic can't delete/overwrite it — see the autostart gotcha.
- **Session type:** Wayland/GNOME (all of the above is Wayland-specific plumbing;
  on Xorg it would "just work").
