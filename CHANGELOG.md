# Changelog

All notable changes to `dotfiles` are documented here.

## 2026-12-15
- Add the Mac ↔ COLORS ssh layer: `windows/wsl-ssh-setup.ps1` (an ssh server inside Ubuntu, a Windows port-2222 forward, a firewall rule, a sign-in task that renews the forward, and `-CheckOnly` to report all four), `tests/remote-ssh.sh` for a live check from either machine, the Tailscale cask in `Brewfile`, and a README section on working from the other machine (PR #6).
- Export `DOTFILES` in `zsh/zshrc` and fall back to `$HOME/dotfiles` in `orchestra()` for child shells (`068ca22`).
- Add offline `orchestra` tutorial and PowerShell piped-output encoding parity (`55cd7b9`, `1e8e435`).
- Use the Ubuntu WSL `agy` session from `orchestra.py` when Windows has no native AGY login (`d5fed3b`).
- Switch paired Mac ↔ COLORS terminal sync to `main` and separate `ai login agy` from legacy Gemini CLI (`404a710`).
- Add 5-minute SSH fast-forward sync (`bin/sync-colors.py`, `bin/install-sync-mac.sh`, `tests/sync-colors.sh`) and Windows/WSL shared checkout support (`6a31c12`, PR #1).
- Document `orchestra` routing, `sync-colors.sh` tests, and `bin/` layout in `README.md`.
