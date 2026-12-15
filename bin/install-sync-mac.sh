#!/bin/bash
# Install a per-user launchd job. Keep the running copy outside the synced tree.
set -euo pipefail
label=local.dotfiles.colors-sync
domain="gui/$(id -u)"
plist="$HOME/Library/LaunchAgents/$label.plist"
runner="$HOME/.local/lib/dotfiles/sync-colors.py"
cd "$HOME/dotfiles"
[[ $(uname) == Darwin && $(git remote get-url colors) == colors-wsl:dotfiles ]]
if [[ -e "$plist" ]] && ! grep -Fq "$runner" "$plist"; then
    echo 'Existing launch agent belongs to another installation.' >&2
    exit 1
fi
mkdir -p "$(dirname "$plist")" "$(dirname "$runner")"
/usr/bin/install -m 700 bin/sync-colors.py "$runner"
/usr/bin/python3 - "$label" "$runner" "$plist" <<'PY'
import plistlib, sys
label, runner, dest = sys.argv[1:]
with open(dest, 'wb') as f:
    plistlib.dump(dict(Label=label, ProgramArguments=['/usr/bin/python3', '-I', runner],
                       StartInterval=300, RunAtLoad=True, ProcessType='Background',
                       EnvironmentVariables={'PATH': '/usr/bin:/bin:/usr/sbin:/sbin'}), f)
PY
plutil -lint "$plist"
if launchctl print "$domain/$label" >/dev/null 2>&1; then
    launchctl bootout "$domain/$label"
fi
launchctl bootstrap "$domain" "$plist"
