#!/bin/bash
# The Mac ↔ COLORS ssh layer, checked from whichever machine runs this: the
# ssh aliases, a live login in each direction, and on COLORS the state of
# windows/wsl-ssh-setup.ps1. Nothing is changed; checks that need the other
# machine are skipped, not failed, when it is not reachable.
#
#   bash tests/remote-ssh.sh

set -uo pipefail

DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"
total=0; failed=0; skipped=0
err="$(mktemp)"; trap 'rm -f "$err"' EXIT

report() { printf '%-4s %s\n' "$1" "$2"; }
skip()  { (( total++ )); (( skipped++ )); report SKIP "$1"; }

t() {   # t <description> <shell code that must succeed>
  (( total++ ))
  if eval "$2" >/dev/null 2>&1; then
    report PASS "$1"
  else
    report FAIL "$1"; failed=$(( failed + 1 ))
  fi
}

# live <description> <ssh-alias> <expected user> [ssh binary and its first arguments…]
# A login as <expected user> passes; an unreachable machine skips; anything
# else (refused, key rejected, wrong user) fails.
live() {
  local desc="$1" alias="$2" expect="$3"; shift 3
  (( total++ ))
  local out
  out="$("$@" -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR "$alias" 'whoami' 2>"$err")"
  local rc=$?
  if [[ $rc == 0 && "$out" == "$expect" ]]; then
    report PASS "$desc"
  elif grep -Eq 'timed out|unreachable|No route to host|Host is down|resolve' "$err"; then
    skip "$desc — $alias is not reachable"
  else
    report FAIL "$desc"; sed 's/^/      /' "$err" >&2; failed=$(( failed + 1 ))
  fi
}

field() {   # field <ssh-alias> <"user btok" style line> [ssh binary, defaults to ssh]
  local alias="$1" want="$2"; shift 2
  # Windows ssh.exe ends its lines with \r, which would defeat the exact match.
  "${@:-ssh}" -G "$alias" 2>/dev/null | tr -d '\r' | grep -qx "$want"
}

# ── where are we? ────────────────────────────────────────────────────────────
# On COLORS the Windows side is reached by absolute paths: over ssh no Windows
# folder is in PATH, so command -v would find nothing.
wssh=""; wps=""
if [[ $(uname) == Linux && -d /mnt/c/Windows ]]; then
  for c in /mnt/c/Windows/System32/OpenSSH/ssh.exe "$(command -v ssh.exe 2>/dev/null)"; do
    [[ -n $c && -e $c ]] && wssh="$c" && break
  done
  for c in /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe "$(command -v powershell.exe 2>/dev/null)"; do
    [[ -n $c && -e $c ]] && wps="$c" && break
  done
fi
wsl_side=0; [[ -n $wssh ]] && wsl_side=1

# ── the Mac reaching COLORS ─────────────────────────────────────────────────
if [[ $wsl_side == 0 ]]; then
  # The port is the gate: without the alias ssh -G would fall back to its
  # defaults, which say port 22 (and the local user's name, which on the Mac
  # is not btok, but on a Linux box elsewhere could be anything).
  if ! field colors-wsl "port 2222"; then
    skip 'no colors-wsl alias in this ssh config'
  else
    t 'colors-wsl points at user btok' 'field colors-wsl "user btok"'
    live 'ssh colors-wsl logs in as btok (Ubuntu inside WSL)' colors-wsl btok ssh
  fi
fi

# ── COLORS reaching the Mac ──────────────────────────────────────────────────
if [[ $wsl_side == 1 ]]; then
  if ! field mac-mini "port 22" "$wssh"; then
    skip 'no mac-mini alias in the Windows ssh config'
  else
    t 'mac-mini points at user buraktokgoz' 'field mac-mini "user buraktokgoz" "$wssh"'
    live 'ssh mac-mini logs in as buraktokgoz' mac-mini buraktokgoz "$wssh"
  fi

  # ── the ssh server side on COLORS ─────────────────────────────────────────
  if [[ -z "$wps" ]]; then
    skip 'powershell.exe not found, cannot run wsl-ssh-setup.ps1 -CheckOnly'
  else
    (( total++ ))
    win_file="$(wslpath -w "$DOTFILES/windows/wsl-ssh-setup.ps1" 2>/dev/null || true)"
    if [[ -z "$win_file" ]]; then
      skip 'cannot turn the path into a Windows one'
    else
      out="$("$wps" -NoProfile -ExecutionPolicy Bypass -File "$win_file" -CheckOnly 2>&1 | tr -d '\r')"
      if [[ ${PIPESTATUS[0]} == 0 ]]; then
        report PASS 'wsl-ssh-setup.ps1 -CheckOnly: ssh server, port proxy, firewall rule, sign-in task'
      else
        report FAIL 'wsl-ssh-setup.ps1 -CheckOnly'; printf '%s\n' "$out" | sed 's/^/      /' >&2
        failed=$(( failed + 1 ))
      fi
    fi
  fi
fi

printf '%d/%d checks passed, %d skipped\n' "$(( total - failed ))" "$total" "$skipped"
(( failed == 0 ))
