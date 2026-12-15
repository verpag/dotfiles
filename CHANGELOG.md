# Changelog

All notable changes to `dotfiles` are documented here.

## 2026-12-15
- Export `DOTFILES` in `zsh/zshrc` and fall back to `$HOME/dotfiles` in `orchestra()` for child shells (`068ca22`).
- Add offline `orchestra` tutorial and PowerShell piped-output encoding parity (`55cd7b9`, `1e8e435`).
- Use the Ubuntu WSL `agy` session from `orchestra.py` when Windows has no native AGY login (`d5fed3b`).
- Switch paired Mac ↔ COLORS terminal sync to `main` and separate `ai login agy` from legacy Gemini CLI (`404a710`).
- Add 5-minute SSH fast-forward sync (`bin/sync-colors.py`, `bin/install-sync-mac.sh`, `tests/sync-colors.sh`) and Windows/WSL shared checkout support (`6a31c12`, PR #1).
- Document `orchestra` routing, `sync-colors.sh` tests, and `bin/` layout in `README.md`.
