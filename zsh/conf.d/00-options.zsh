# Options, history and tab-completion.

# ── History ──────────────────────────────────────────────────────────────
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000

setopt extendedhistory       # remember when each command was run
setopt sharehistory          # one history shared by all terminal windows
setopt hist_ignore_all_dups  # a repeated command keeps only its newest copy
setopt hist_ignore_space     # a leading space keeps a command out of history
setopt hist_reduce_blanks    # collapse repeated spaces before saving
setopt hist_find_no_dups     # never list a command twice while searching
setopt hist_verify           # expand `!cmd` first so it can be edited

# ── Day-to-day behaviour ─────────────────────────────────────────────────
setopt autocd                # type a folder name (or `..`) to enter it
setopt autopushd pushdsilent # remember visited folders: `d` lists, `cd -2` jumps back
setopt interactivecomments   # allow comments typed at the prompt
setopt nobeep                # no beeping
setopt noflowcontrol         # give Ctrl-S and Ctrl-Q back to shortcuts
setopt correct               # offer to fix typos in command names
setopt extendedglob          # richer wildcards: *(.), **/*.js, <1-20>.txt
setopt numericglobsort       # sort image2 before image10
setopt longlistjobs          # more detail about background jobs
setopt rmstarwait            # a short pause before `rm *` in certain cases

export EDITOR="${EDITOR:-nano}"         # used by Ctrl-X Ctrl-E, git commit, …
command -v bat >/dev/null && export MANPAGER="sh -c 'col -bx | bat -l man -p'"  # coloured man pages

# ── Icons ─────────────────────────────────────────────────────────────────
# The icons (in the prompt and in file listings) need a "Nerd Font". iTerm2
# gets one from the profile in this repo, so there they are on. In every
# other terminal they are off, to avoid broken characters. If your terminal
# uses a Nerd Font too, put `DOTFILES_ICONS=1` in ~/.zshrc.local.
if [[ -z ${DOTFILES_ICONS:-} ]]; then
  if [[ "$TERM_PROGRAM" == iTerm.app ]]; then DOTFILES_ICONS=1; else DOTFILES_ICONS=0; fi
fi

# ── Tab completion ───────────────────────────────────────────────────────
autoload -Uz compinit
# Creating the completion cache is slow, so do it at most once a day.
if [[ ! -f "$HOME/.zcompdump" || -n "$(find "$HOME/.zcompdump" -mmin +1440 2>/dev/null)" ]]; then
  compinit
else
  compinit -C
fi

zstyle ':completion:*' menu select                           # choose with the arrow keys
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={a-zA-Z}'   # case does not matter
zstyle ':completion:*' group-name ''                         # group matches by type
zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'
