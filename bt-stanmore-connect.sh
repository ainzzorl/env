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
