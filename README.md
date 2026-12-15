# dotfiles

A simple, colourful terminal setup for macOS: zsh + [Starship](https://starship.rs) + [iTerm2](https://iterm2.com), with about 70 shortcuts that expand as you type and a built-in cheat sheet.

```
…/dotfiles on main ( !1 ?2 )                the prompt: folder, branch, what changed
❯ cheat git                                every shortcut, with what it does
```

## What you get

- **A prompt that tells you where you are.** The current folder, the git branch and the state of the repository: changed files, staged files, files git has never seen, commits not pushed yet. It also says how long a slow command took, and turns red when the last command failed.
- **A status bar in iTerm2** with the git state, the current folder and the time.
- **Shortcuts that teach themselves.** Type `gs`, press Space, and the line expands into `git status -sb`. Type the long form instead and you get a one-line reminder about the shortcut. `cheat` lists all of them.
- **Informative listings.** A bare `ls` shows sizes, dates and git status. `lt` draws a folder tree. `brief` gives a folder listing plus a git summary.
- **Comfortable typing.** Grey suggestions from your history, colours while you type, and fuzzy search for commands, files and folders.
- **Three colour themes** in iTerm2: Catppuccin Mocha (the default), Tokyo Night and Dracula.

## Requirements

macOS with [Homebrew](https://brew.sh). The full look needs iTerm2; in any other terminal everything works with plain symbols.

## Install

```sh
git clone https://github.com/verpag/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

`install.sh` does three things, and it is safe to run it again at any time:

1. Installs the programs listed in [Brewfile](Brewfile), including the font with the icons in it.
2. Links `~/.zshrc` to `zsh/zshrc` in this folder, so an edit in the repo applies to every new terminal window.
3. Links the iTerm2 profiles into iTerm2 and makes **Main** the profile for new windows, unless one of the themes already is.

It refuses to start if a configuration file has a syntax error, and it deletes nothing: every file it replaces is first copied to `~/dotfiles-backup/<date>/`. If you already have a `.zshrc`, its contents are kept in `~/.zshrc.local`, so whatever it set up keeps working.

To leave out step 1, run `./install.sh --no-brew`.

## Windows

The same terminal on Windows: this zsh setup in Ubuntu (WSL), the same font, themes and similar keys in Windows Terminal, VS Code and Cursor, and the same prompt and shortcuts in PowerShell 7.

```powershell
git clone https://github.com/verpag/dotfiles.git $HOME\dotfiles
pwsh -ExecutionPolicy Bypass -File $HOME\dotfiles\windows\install.ps1
```

It needs PowerShell 7, Windows Terminal and Ubuntu (`wsl --install -d Ubuntu`). Settings files are backed up next to the original before they change. `-NoPrograms` and `-NoUbuntu` leave those steps out.

To let other machines reach this Ubuntu over ssh, see [windows/wsl-ssh-setup.ps1](windows/wsl-ssh-setup.ps1) and the *Working on one machine from the other* section below.

## First steps

Open a new iTerm2 window, then:

| Type | To see |
| --- | --- |
| `cheat` | every group of shortcuts |
| `cheat git` | one group, or every shortcut matching a word |
| `cheat keys` | the keyboard shortcuts, in the shell and in iTerm2 |
| `brief` | a folder listing and a git summary for where you are |

## Shortcuts

`shortcut gs "git status -sb" "branch and changed files"` in [zsh/conf.d/20-shortcuts.zsh](zsh/conf.d/20-shortcuts.zsh) does three things at once: it defines the alias, it makes `gs` expand when you press Space or Enter, and it adds the row to `cheat`.

Expansion only happens where a command can start: at the beginning of the line, after `;` `|` `&&` or `(`, or after `sudo`. As an argument or inside quotes, a shortcut is left alone. `cheat` only lists what is installed on your machine.

A few to start with:

| | | |
| --- | --- | --- |
| `gs` | `git status -sb` | branch and changed files |
| `ga` · `gcm` · `gp` | `git add` · `git commit -m` · `git push` | stage, commit, push |
| `glog` | `git log --oneline --graph --decorate -15` | the last commits as a graph |
| `gsw` · `gco` | `git switch` · `git checkout` | change branch |
| `grt` | `cd` to the repository root | jump to the top of the project |
| `lg` | `lazygit` | a full-screen dashboard for the repository |
| `ls` | detailed listing with git status | `ls -la` and every other form is still the normal `ls` |
| `lt` | folder tree | `lt 3` goes three levels deep |
| `lnew` · `lbig` | newest · largest files first | |
| `..` · `...` · `....` | one · two · three folders up | |
| a folder name | enters the folder | |
| `cd -` | back to the folder you were in before | |
| `mkcd name` | create a folder and enter it | |
| `venv` · `von` · `voff` | Python virtual environment: create · activate · deactivate | |
| `srv` | serve the current folder on port 8000 | |
| `myip` · `ports` · `port 8080` | public IP · programs listening on a port | |
| `sys` | `btop` | live CPU, memory and network |

### Keyboard shortcuts

`cheat keys` is the complete list. The ones this setup adds:

| Key | |
| --- | --- |
| `↑` `↓` | history, starting with what you already typed |
| `Ctrl-R` · `Ctrl-T` · `Alt-C` | fuzzy-search history · files · folders |
| `End` | accept the grey suggestion |
| `Ctrl-X Ctrl-E` | edit the command line in your editor |
| `Ctrl-S` | put `sudo` in front of the command, or take it away |
| `Ctrl-Z` | suspend a running program; press it again at the prompt to bring it back |
| `Alt-←` `Alt-→` `Alt-⌫` | move and delete by word |

The left Option key acts as Alt in iTerm2; the right one still types symbols. In Terminal.app, switch on *Settings → Profiles → Keyboard → Use Option as Meta key* to get the `Alt` shortcuts.

## Shared terminal setup

On macOS use the installer above. On WSL with zsh installed, run
`bash install.sh --no-brew` and start zsh. From a permanent Windows checkout,
`.\windows\install-both.ps1` links the same checkout into the default WSL
distribution and both PowerShell profiles. Use `-Distribution Ubuntu` to
choose a distribution. Existing regular profiles are backed up before
appending a loader. New profiles use symlinks when available, otherwise a
loader. For Windows alone run `.\windows\install-orchestra.ps1`.
Reopen the shells. Install Starship on each system for the shared prompt.

| Command | Purpose |
| --- | --- |
| `dot`, `orchestra` | Open dotfiles or AI-Orchestrator. Override the latter with ORCHESTRA_HOME. |
| `ai status` | Show executable paths and supported login checks. |
| `ai login grok` | Start native sign-in for grok, agy, zcode, codex or claude. Use agy for personal Google accounts. |
| `ai token` | Check environment variable presence. OAuth sessions can work with all variables unset. |
| `edit FILE`, `config local` | Use EDITOR to edit a file or machine-specific settings. Set EDITOR to one executable. |
| `config ai`, `config prompt`, `zshrc`, `reload` | Edit AI helpers, Starship or the active shell profile, then reload. |
| `orchestra kod "task"` | Send a coding request to the existing COLORS ZCode queue. |
| `orchestra konsept "task"` | Run a concept task through the local Antigravity CLI. |
| `orchestra kod --via agy "task"` | Ask AGY for code. Use `--via zcode` for a GLM concept. |
| `orchestra agy "task"` | Send one explicit, text-only AGY request in plan mode. |
| `orchestra gemini "task"` | Legacy Gemini CLI for separately configured API or enterprise access. |

Keep provider sign-ins, keys and tokens on each system. Never link credential
folders into git. Local overrides go in `~/.zshrc.local` or `~/.dotfiles.local.ps1`.
One-off requests use the selected provider account and may consume quota.
The ZCode role uses the shared queue. Other local CLI requests bypass it. Avoid secrets in arguments. Windows batch
launchers require running the native interactive CLI directly.

## Working on one machine from the other

The Mac mini and COLORS reach each other over ssh through a [Tailscale](https://tailscale.com) tunnel — from any network, with a key, no password:

```
Mac mini ── ssh colors-wsl (port 2222) ──▶ Ubuntu inside WSL on COLORS
COLORS   ── ssh mac-mini   (port 22)   ──▶ macOS on the Mac mini
```

The same `colors-wsl` alias also carries the 5-minute checkout sync and the `colors-wsl:dotfiles` git remote, so the shared setup above rests on this layer.

One-time setup:

1. **Tailscale on both machines, signed in to the same account.** `brew bundle` installs it on the Mac; on Windows: `winget install --id Tailscale.Tailscale -e`. `tailscale status` lists every machine with its stable `100.x.y.z` address.
2. **On COLORS**, in an administrator PowerShell: `.\windows\wsl-ssh-setup.ps1`. It installs an ssh server inside Ubuntu, forwards Windows port 2222 to it, opens the firewall for the local network and the Tailscale range, and adds a sign-in task that renews the forward whenever WSL comes back with a new address. `-CheckOnly` reports the state of all four pieces without changing anything.
3. **On the Mac:** System Settings → General → Sharing → turn on *Remote Login*.
4. **Keys, once in each direction.** On the Mac: `ssh-copy-id colors-wsl` (the Ubuntu password, one last time). On COLORS: `type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh mac-mini "cat >> ~/.ssh/authorized_keys"` (the Mac password, one last time).
5. **Aliases.** In `~/.ssh/config` on the Mac:

   ```
   Host colors-wsl colors-win
       HostName <COLORS address from tailscale status>
       IdentityFile ~/.ssh/id_rsa
       IdentitiesOnly yes
   Host colors-wsl
       Port 2222
       User <Ubuntu user>
   Host colors-win
       Port 22
       User <Windows user>
   ```

   In `%USERPROFILE%\.ssh\config` on COLORS:

   ```
   Host mac-mini
       HostName <Mac address from tailscale status>
       Port 22
       User <macOS user>
       IdentityFile %USERPROFILE%\.ssh\id_ed25519
       IdentitiesOnly yes
   ```

6. **In ZCode:** Settings → Remote devices → New connection → *Import from SSH config* — `colors-wsl` on the Mac, `mac-mini` on COLORS. The first connection installs ZCode's remote component on the other machine.

| From | Command | Lands in |
| --- | --- | --- |
| the Mac | `ssh colors-wsl` | Ubuntu on COLORS; `/mnt/c` is the Windows drive |
| the Mac | `ssh colors-win` | Windows on COLORS — only with an ssh server there, which this setup does not install |
| COLORS | `ssh mac-mini` | macOS on the Mac mini |

`bash tests/remote-ssh.sh` checks this layer from either machine, and skips what needs the other one when it is offline.

When it does not connect: `tailscale status` on both sides, and on COLORS `Start-ScheduledTask 'WSL SSH forward'` in an administrator PowerShell, then `.\windows\wsl-ssh-setup.ps1 -CheckOnly`.

## Optional AI tools

Run `cheat ai` to find Grok, Gemini and ZCode. The shell also checks
`~/.grok/bin` for the [official Grok CLI](https://x.ai/build).

For Gemini and ZCode, install Node 24 and the ZCode desktop app in
`/Applications`. From the repository root, run the following once.

```sh
mkdir -p ~/.local/bin
npm install -g --prefix "$HOME/.local/share/cli-runtime" @google/gemini-cli
ln -s "$PWD/bin/gemini" ~/.local/bin/gemini
ln -s "$PWD/bin/zcode" ~/.local/bin/zcode
exec zsh -l
```

If projects use an older Node, place a Node 24 executable at
`~/.local/share/cli-runtime/bin/node`. Only the two launchers use that
directory. Gemini also supports a global npm install managed by nodenv.
ZCode uses the app's bundled `Resources/glm/zcode.cjs` entry point.

### Orchestra CLI routing (`orchestra`)

`zsh/conf.d/41-ai.zsh` and `bin/orchestra.py` provide quick terminal routing into `AI-Orchestrator`:

```sh
orchestra                         # cd into AI-Orchestrator (ORCHESTRA_HOME or ~/AI-Orchestrator)
orchestra check                   # run `ai status` for installed CLIs and sessions
orchestra kod "task"              # route coding/test drafts to the COLORS ZCode queue
orchestra konsept "task"          # route design/concept drafts to local Antigravity CLI (agy)
orchestra agy "task"              # run Antigravity CLI directly
ai login agy                      # sign in to Antigravity CLI separately from legacy Gemini CLI
```

`zsh/zshrc` exports `DOTFILES` so child shells (such as agent command runners) find `bin/orchestra.py` reliably. On Windows, if no native Windows `agy` login exists, `orchestra.py` falls back to the Ubuntu WSL `agy` session.

## Themes

iTerm2 gets three profiles: **Main** (Catppuccin Mocha), **Tokyo Night** and **Dracula**. The prompt uses the terminal's own colours, so it follows the theme. To switch, open the **Profiles** menu and pick one. To make another one the default: *Settings → Profiles → Other Actions → Set as Default*.

The font is JetBrains Mono Nerd Font at 15 pt. To change the size or anything else every theme shares, edit [iterm2/build-profiles.py](iterm2/build-profiles.py) and run it, or edit [iterm2/profiles/1-main.json](iterm2/profiles/1-main.json) directly; iTerm2 picks up the change immediately. The status bar is defined in the same place.

Changing a profile in iTerm2's own Settings window works too, but iTerm2 then writes the change into the file, in its own layout. After it has done so, commit the files or undo the change with `git checkout iterm2/profiles`.

The two themes inherit from **Main**, and **Main** from iTerm2's built-in **Default** profile. That last one is on purpose: when iTerm2 writes a profile back to its file, it leaves out every setting that equals the parent's, so a profile must never be its own parent. Keep a profile named **Default**, or change `PARENT_NAME` in the builder.

**If a new window looks plain** — small font, no icons, no status bar — it is not using one of these profiles. iTerm2 reads its profiles when it starts, so quit and reopen it first, then check the name at the top of the window. If **Main** has lost its settings, `python3 iterm2/build-profiles.py` builds all three files again.

## Make it yours

- **Personal settings** go in `~/.zshrc.local`: version managers, extra `PATH` entries, your own shortcuts. It loads after everything except the program integrations, and it is never part of the repo.
- **Your own shortcuts**, in the same file:

  ```zsh
  group "Work"
  shortcut standup "code ~/notes" "open my notes"
  ```

- **Icons** are on in iTerm2 and off everywhere else. If your terminal uses a Nerd Font too, put `DOTFILES_ICONS=1` in `~/.zshrc.local`.
- **Typing hints** can be switched off for a terminal window with `hints off`.
- **The prompt** is [starship/starship.toml](starship/starship.toml); [plain.toml](starship/plain.toml) is the same prompt without icons, for terminals that have no Nerd Font.

## Tests

After changing anything, six checks make sure it all still works. They run in throwaway folders, so your own files, history and settings are not touched:

```sh
zsh -f tests/abbreviations.zsh                     # where a shortcut expands, and where it must not
python3 tests/pty_test.py                          # starts zsh in a pseudo-terminal and types into it
TERM_PROGRAM=iTerm.app python3 tests/pty_test.py   # the same, as iTerm2 would
zsh -ic 'source tests/functions.zsh'               # runs every helper function and git shortcut for real
bash tests/install_test.sh                         # installs and uninstalls into a scratch home folder
python3 tests/profiles_test.py                     # the iTerm2 profiles: complete, and what the builder makes
bash tests/sync-colors.sh                          # Mac <-> COLORS clean fast-forward and pause-on-dirty rules
```

## Files

```
zsh/zshrc                     entry point, linked from ~/.zshrc
zsh/conf.d/00-options.zsh     history, options, tab-completion
zsh/conf.d/10-cheatsheet.zsh  the `cheat` command and the typing hints
zsh/conf.d/20-shortcuts.zsh   every shortcut
zsh/conf.d/30-keys.zsh        keyboard shortcuts
zsh/conf.d/40-plugins.zsh     fzf, zoxide, autosuggestions, Starship, highlighting
zsh/conf.d/41-ai.zsh          `ai` / `orchestra` shell functions and CLI wrappers
bin/                          `orchestra.py`, `sync-colors.py`, `install-sync-mac.sh`, CLI shims
starship/                     the prompt
iterm2/                       the iTerm2 profiles, and the script that builds them
tests/                        the checks described under Tests
windows/                      the same setup for Windows and Ubuntu (WSL)
CHANGELOG.md                  notable terminal & sync changes
Brewfile                      the programs to install
install.sh
```

## Uninstall

```sh
~/dotfiles/install.sh --uninstall
```

It removes the links, puts back the previous `~/.zshrc` and restores the previous iTerm2 default profile. `~/.zshrc.local` is yours and is left alone.

## Thanks

The colour schemes come from their own projects, all under the MIT licence: [Catppuccin](https://github.com/catppuccin/catppuccin), [Tokyo Night](https://github.com/folke/tokyonight.nvim) and [Dracula](https://github.com/dracula/dracula-theme). The icons are from [Nerd Fonts](https://www.nerdfonts.com).

## Licence

MIT. See [LICENSE](LICENSE).

### Windows and WSL using one Git checkout

Use `$HOME\dotfiles` on Windows. On WSL, `~/.zshrc` points to its
`zsh/zshrc`. WSL loads `windows/wsl.zsh` automatically. Windows Terminal
uses icons by default. Set DOTFILES_ICONS to 0 for a plain prompt.
PowerShell 7 loads the shared abbreviations when PSReadLine is present.
`reload` reloads the managed profile. Use `ai status` after starting a fresh
shell. Credential checks are local to the CLI installation in that shell.

### Sync between the Mac and COLORS

The two personal checkouts share the branch `main`.
Windows and WSL edit one checkout. The Mac uses the Git remote `colors`
at `colors-wsl:dotfiles` over the existing SSH connection. GitHub stays
separate. Only commit files you intend to share with both machines.

Run `python3 ~/dotfiles/bin/sync-colors.py --check` on the Mac to compare
commits. Omit `--check` to fast-forward the older checkout. Both trees
must be clean. Changes that have not been committed, a branch switch, or
diverging commits pause the transfer. No automatic commit, reset or merge
commit is performed. A failed connection is retried at the next interval.

Run `bash ~/dotfiles/bin/install-sync-mac.sh` to install or update the
per-user launch agent. It checks every five minutes while the Mac user is
logged in and awake. The installed script is a separate copy. Read the last
result with `cat ~/.local/state/dotfiles/status`. Open a new shell after
profile changes. To stop syncing, run these commands on the Mac.

```sh
launchctl bootout "gui/$(id -u)/local.dotfiles.colors-sync"
mv ~/Library/LaunchAgents/local.dotfiles.colors-sync.plist ~/.local/state/dotfiles/
```
