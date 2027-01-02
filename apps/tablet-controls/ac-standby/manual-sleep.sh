#!/bin/sh
# Explicit user invocation. Never invoked by the watchdog/daemon.
set -eu
APP="/Applications/Tablet Controls.app/Contents/MacOS/tablet-controls"
if [ -x "$APP" ]; then "$APP" --allow-ac-sleep; fi
# One bounded settling delay, not a polling loop. Refuse to request sleep if hold remains.
sleep 0.5
assertions=$(/usr/bin/pmset -g assertions) || { echo "Cannot verify standby release"; exit 1; }
if printf '%s\n' "$assertions" | /usr/bin/grep -Fq "Tablet Controls: AC-only unattended display-off"; then
    echo "AC standby hold remains; wake display or turn off the AC option first"; exit 1
fi
exec /usr/bin/pmset sleepnow
