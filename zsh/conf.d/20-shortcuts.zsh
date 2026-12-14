# Every shortcut, in the same groups that `cheat` shows.
#
#   shortcut NAME "COMMAND" "what it does"
#       alias + abbreviation (type NAME, press Space) + a cheat-sheet row
#   list "NAME" "PROGRAM" "what it does"
#       a cheat-sheet row for a command defined below or installed separately;
#       `cheat` leaves the row out while PROGRAM is not installed
#       (PROGRAM empty = always shown)
#
# To add your own, do the same in ~/.zshrc.local.

# ── Get started ───────────────────────────────────────────────────────────
group "Get started"
list "cheat" "" "this cheat sheet (cheat git / cheat keys / cheat <word>)"
list "brief" "" "folder listing plus a git summary for where you are"
list "hints off" "" "silence the 💡 typing hints (hints on to undo)"
list ".. · ... · ...." "" "up one · two · three folders"
list "<folder>" "" "a folder name on its own enters the folder"
list "cd -" "" "back to the folder you were in before"
shortcut reload "source ~/.zshrc" "reload the shell config after editing it"

# Going up. zsh's auto-cd (a folder name typed as the command) only takes a
# line typed at the prompt, so these are functions and work everywhere.
..()   { cd ..; }
...()  { cd ../..; }
....() { cd ../../..; }

brief() {
  local branch
  if git rev-parse --is-inside-work-tree &>/dev/null; then
    branch=$(command git rev-parse --abbrev-ref HEAD 2>/dev/null)
    print -r -- "${_C_BOLD}Git${_C_RESET} ${_C_GRAY}branch${_C_RESET} $branch"
    command git status -sb
    command git --no-pager log --oneline -5 2>/dev/null   # nothing to show before the first commit
  fi
  ls
}

# ── Files & folders ───────────────────────────────────────────────────────
group "Files & folders"
EZA_OPTS="--group-directories-first"   # the look of every listing below (see 00-options.zsh for icons)

# Every listing goes through here.
#  - eza draws icons only where the font has them (DOTFILES_ICONS, 00-options.zsh);
#    its own `--icons=auto` cannot tell which font iTerm2 uses, so the choice is explicit.
#  - eza takes the file names from its input whenever that is not a terminal (in a
#    `while read` loop, in a script) and then lists nothing. A listing that names
#    no file or folder therefore gets "." — only with --stdin is the input the point.
eza() {
  local -a args=("$@")
  local arg
  (( DOTFILES_ICONS )) && args=(--icons=always "${args[@]}")
  for arg in "$@"; do
    if [[ $arg != -* || $arg == --stdin ]]; then
      command eza "${args[@]}"
      return
    fi
  done
  command eza "${args[@]}" .
}

shortcut l     "eza $EZA_OPTS" "list files, compact"
shortcut la    "eza -a $EZA_OPTS" "the same, including hidden files"
shortcut ll    "eza -lah --git --no-user --time-style=relative $EZA_OPTS" "detailed: size, date, git status, hidden files"
shortcut ldirs "eza -D $EZA_OPTS" "only the folders"
shortcut lnew  "eza -la --sort=modified --reverse --time-style=relative $EZA_OPTS" "newest files first"
shortcut lbig  "eza -la --sort=size --reverse $EZA_OPTS" "largest files first"

# A bare `ls` is a detailed listing with git status (and icons where the
# font has them). `ls` with any argument is the ordinary ls, so every flag
# you know still works.
ls() {
  if (( $# )); then
    command ls "$@"
  elif (( $+commands[eza] )); then
    eza -l --git --no-user --time-style=relative ${=EZA_OPTS}
  else
    command ls
  fi
}
lt() {   # lt [number of levels] [folder]
  local level=2
  [[ $1 == [0-9]* ]] && { level="$1"; shift; }
  eza --tree --level="$level" --git-ignore ${=EZA_OPTS} "$@"
}
list "ls" "eza" "detailed listing with git status; with arguments it is the normal ls"
list "lt [levels]" "eza" "folder tree, two levels by default"

duh()  { setopt local_options null_glob; du -sh -- * .[!.]* 2>/dev/null | sort -h; }
big()  { du -ah -- "${1:-.}" 2>/dev/null | sort -rh | head -20; }
mkcd() { (( $# )) || { echo "usage: mkcd <folder>"; return 1 }; mkdir -p -- "$1" && cd -- "$1"; }
list "duh" "" "size of each item here, smallest first"
list "big [folder]" "" "the 20 biggest files in a folder tree"
list "mkcd name" "" "create a folder and enter it"

# Extract any archive. macOS's own tar opens tar, tgz, zip, 7z and rar; a
# plain .gz / .bz2 / .xz holds one compressed file and is decompressed in place.
extract() {
  (( $# )) || { echo "usage: extract <archive>…"; return 1 }
  local f
  for f in "$@"; do
    case "$f" in
      *.tar|*.tar.*|*.tgz|*.tbz2|*.txz) tar -xf "$f" ;;
      *.gz)  gunzip  -- "$f" ;;
      *.bz2) bunzip2 -- "$f" ;;
      *.xz)  unxz    -- "$f" ;;
      *)     tar -xf "$f" ;;
    esac
  done
}
list "extract file…" "" "unzip / untar / unrar any archive"

# Move files to the Trash instead of deleting them. Recent macOS versions
# ship a `trash` command; this fallback covers the ones that do not.
if ! command -v trash >/dev/null; then
  trash() {
    local f
    for f in "$@"; do
      osascript -e "tell application \"Finder\" to delete (POSIX file \"${f:A}\" as alias)" >/dev/null
    done
  }
fi
list "trash files…" "trash" "move files to the Trash instead of deleting them"

bak()   { (( $# )) || { echo "usage: bak <file>"; return 1 }; cp -p -- "$1" "$1.bak-$(date +%Y%m%d-%H%M)"; }
clip()  {
  if [[ ! -t 0 ]]; then pbcopy
  elif (( $# )); then pbcopy < "$1"
  else print -n -- "$PWD" | pbcopy; echo "copied $PWD"
  fi
}
finder() { open .; }
cdf()    {
  local target
  target=$(osascript -e 'tell application "Finder" to if (count of Finder windows) > 0 then get POSIX path of (target of front Finder window)')
  [[ -n "$target" ]] && cd "$target" || echo "No Finder window is open." >&2
}
list "bak file" "" "save a dated backup copy of a file"
list "clip [file]" "pbcopy" "copy a file, or the current path, to the clipboard"
list "finder" "open" "open the current folder in Finder"
list "cdf" "osascript" "cd to the folder that is open in Finder"

# ── Search & inspect ──────────────────────────────────────────────────────
group "Search & inspect"
list "fd text" "fd" "find files by name (fd -e js login = only .js files)"
list "rg text" "rg" "search inside files (rg -i = ignore case, rg -t js = one language)"
hgrep() { builtin fc -l -n 1 | grep -i -- "$*"; }
shortcut psg "pgrep -fl" "find a running program by name"
ports() { lsof -nP -iTCP -sTCP:LISTEN; }
port()  { (( $# )) || { echo "usage: port <number>"; return 1 }; lsof -nP -iTCP:"$1"; }
list "hgrep word" "" "search everything you have ever typed"
list "ports" "lsof" "programs listening on a network port"
list "port 8080" "lsof" "what is using that port"
list "sys" "btop" "live CPU, memory and network monitor"

# ── Git ───────────────────────────────────────────────────────────────────
group "Git"
shortcut g        "git" "shorthand for git"
shortcut gs       "git status -sb" "branch and changed files, short"
shortcut gst      "git status" "the full status"
shortcut gd       "git diff" "unstaged changes"
shortcut gds      "git diff --staged" "staged changes"
shortcut ga       "git add" "stage a file (ga . stages everything)"
shortcut gaa      "git add --all" "stage all changes, including new and deleted files"
shortcut gap      "git add -p" "stage changes hunk by hunk"
# `git reset` rather than `git restore --staged`: the latter refuses to work
# until the repository has its first commit.
shortcut gunstage "git reset -q --" "unstage a file (gunstage . unstages everything)"
shortcut grs      "git restore" "throw away the changes to a file"
shortcut gcm      "git commit -m" "commit with a message"
shortcut gcam     "git commit -a -m" "commit every tracked change with a message"
shortcut gamend   "git commit --amend --no-edit" "add staged changes to the last commit"
shortcut glog     "git log --oneline --graph --decorate -15" "the last 15 commits as a graph"
shortcut gloga    "git log --oneline --graph --decorate --all -25" "the same across every branch"
shortcut gsh      "git show" "what a commit changed"
shortcut gsw      "git switch" "switch to another branch"
shortcut gswc     "git switch -c" "create a branch and switch to it"
shortcut gco      "git checkout" "checkout a branch or a file"
shortcut gcb      "git checkout -b" "create a branch and check it out"
shortcut gb       "git branch" "list branches"
shortcut gba      "git branch -a" "list branches, including remote ones"
shortcut gbd      "git branch -d" "delete a branch that was merged"
shortcut gf       "git fetch" "download what changed on the remote"
shortcut gfa      "git fetch --all --prune" "from every remote, and forget deleted branches"
shortcut gl       "git pull" "fetch and merge"
shortcut glr      "git pull --rebase" "fetch and rebase on top"
shortcut gp       "git push" "upload your commits"
shortcut gpf      "git push --force-with-lease" "force-push, refusing to overwrite new work"
shortcut gm       "git merge" "merge a branch"
shortcut grb      "git rebase" "rebase onto a branch"
shortcut grbi     "git rebase -i" "rebase interactively: reorder, squash, reword"
shortcut gpick    "git cherry-pick" "copy a commit onto this branch"
shortcut gstl     "git stash list" "saved stashes"
shortcut gsta     "git stash push" "put changes aside"
shortcut gstp     "git stash pop" "bring the last stash back"
shortcut gstd     "git stash drop" "throw away the last stash"
shortcut gr       "git remote" "list remotes"
shortcut grv      "git remote -v" "remotes with their addresses"
shortcut gra      "git remote add" "add a remote"
shortcut gcl      "git clone" "download a repository"
shortcut gho      "gh repo view --web" "open this repository on GitHub"
shortcut grt      'cd "$(git rev-parse --show-toplevel || echo .)"' "jump to the root of the repository"
list "lg" "lazygit" "a full-screen dashboard for the repository (q quits)"

# ── Projects ──────────────────────────────────────────────────────────────
group "Projects"
shortcut py "python3" "Python 3"
shortcut pj "jq ." "pretty-print JSON"
venv() {   # venv [folder]
  local d="${1:-.venv}"
  python3 -m venv "$d" && source "$d/bin/activate" && echo "activated $d"
}
von()  {   # von [folder]
  local d="${1:-.venv}"
  if [[ -f "$d/bin/activate" ]]; then
    source "$d/bin/activate"
  else
    echo "no virtual environment in $d — create one with: venv $d" >&2
    return 1
  fi
}
voff() {
  if (( $+functions[deactivate] )); then deactivate; else echo "no virtual environment is active."; fi
}
srv() {   # srv [port]
  # Not plain `python3 -m http.server`: before it starts, that looks up the name
  # of this computer, and on macOS the lookup can take half a minute.
  python3 - "${1:-8000}" <<'PY'
import functools, http.server, os, socketserver, sys

class Server(http.server.ThreadingHTTPServer):
    def server_bind(self):
        socketserver.TCPServer.server_bind(self)   # HTTPServer's own would do the lookup
        self.server_name, self.server_port = "localhost", self.server_address[1]

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=os.getcwd())
with Server(("", int(sys.argv[1])), handler) as httpd:
    print(f"Serving {os.getcwd()} at http://localhost:{httpd.server_address[1]}/  (Ctrl-C stops it)",
          file=sys.stderr)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
PY
}
list "venv [name]" "python3" "create a Python virtual environment and activate it"
list "von / voff" "" "activate / deactivate it"
list "srv [port]" "python3" "serve this folder over HTTP (default port 8000)"

shortcut ni  "npm install" "install the dependencies"
shortcut nid "npm install --save-dev" "install a development dependency"
shortcut nig "npm install --global" "install globally"
shortcut nr  "npm run" "run a script from package.json"
shortcut nb  "npm run build" "the build script"
shortcut ns  "npm start" "start"
shortcut nt  "npm test" "test"

shortcut dk   "docker" "shorthand for docker"
shortcut dkc  "docker compose" "shorthand for docker compose"
shortcut dps  "docker ps" "running containers"
shortcut dpsa "docker ps -a" "every container"
shortcut di   "docker images" "downloaded images"

# ── macOS ─────────────────────────────────────────────────────────────────
group "macOS"
shortcut myip       "curl -s ifconfig.me" "your public IP address"
shortcut localip    "ipconfig getifaddr en0" "your address on the local network"
shortcut flushdns   "sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder" "clear the DNS cache"
shortcut showhidden "defaults write com.apple.finder AppleShowAllFiles -bool true && killall Finder" "show hidden files in Finder"
shortcut hidehidden "defaults write com.apple.finder AppleShowAllFiles -bool false && killall Finder" "hide them again"
shortcut battery    "pmset -g batt" "battery status"
shortcut lock       "pmset displaysleepnow" "lock the screen"
shortcut brewup     "brew update && brew upgrade" "update Homebrew and everything installed with it"

# ── These dotfiles ────────────────────────────────────────────────────────
group "Dotfiles"
dot()  { cd "$DOTFILES"; }
zc()   { "${EDITOR:-nano}" "$DOTFILES/zsh/conf.d/20-shortcuts.zsh"; }
icfg() { "${EDITOR:-nano}" "$DOTFILES/iterm2/profiles/1-main.json"; }
list "dot" "" "go to the dotfiles folder"
list "zc" "" "edit your shortcuts"
list "icfg" "" "edit the iTerm2 profile: font size, colours, status bar"
