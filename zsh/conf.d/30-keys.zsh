# Keyboard shortcuts. ⌃ = Ctrl, ⌥ = Option.
# They are listed by `cheat keys` at the bottom of this file.

bindkey -e   # the macOS-standard keys: ⌃A ⌃E ⌥B ⌥F ⌃W ⌃_ …

# ── Keys that terminals report in more than one way ──────────────────────
_accept-suggestion() {
  # End: accept the grey suggestion when the cursor is already at the end.
  if [[ $CURSOR -ge ${#BUFFER} && -n $POSTDISPLAY && $+widgets[autosuggest-accept] ]]; then
    zle autosuggest-accept
  else
    zle end-of-line
  fi
}
zle -N _accept-suggestion

bindkey '^[[H'    beginning-of-line     # Home
bindkey '^[[1~'   beginning-of-line
bindkey '^[OH'    beginning-of-line
bindkey '^[[F'    _accept-suggestion    # End
bindkey '^[[4~'   _accept-suggestion
bindkey '^[OF'    _accept-suggestion
bindkey '^[[3~'   delete-char           # Delete forward
bindkey '^[[1;5C' forward-word          # ⌃→
bindkey '^[[1;5D' backward-word         # ⌃←
bindkey '^[^[[C'  forward-word          # ⌥→  (iTerm2 sends ⌥ as Esc+)
bindkey '^[^[[D'  backward-word         # ⌥←
bindkey '^[^?'    backward-kill-word    # ⌥⌫
bindkey '^[^H'    backward-kill-word    # ⌥⌃⌫

# ── History ───────────────────────────────────────────────────────────────
# ↑ and ↓ search for commands that start with what has already been typed.
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

# ── Custom widgets ────────────────────────────────────────────────────────
# ⌃X ⌃E  open the command line in $EDITOR
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^X^E' edit-command-line

# ⌃S  put sudo in front of the command, or take it away again
_sudo-toggle() {
  [[ -n $BUFFER ]] || return
  if [[ $BUFFER == (sudo|doas)\ * ]]; then
    BUFFER="${BUFFER#* }"
  else
    BUFFER="sudo $BUFFER"
  fi
  CURSOR=${#BUFFER}
}
zle -N _sudo-toggle
bindkey '^S' _sudo-toggle

# ⌃Z  at the prompt: bring back the program you suspended with ⌃Z earlier
_resume() {
  (( ${#jobstates} )) || return          # nothing to bring back
  zle push-input                          # keep whatever was being typed
  zle reset-prompt
  BUFFER="fg"
  zle accept-line
}
zle -N _resume
bindkey '^Z' _resume

# Shortcuts expand as you type: `gs` + Space becomes `git status -sb`.
# This only happens in command position (start of the line, after ; | && (,
# or after sudo), so a shortcut used as an argument or inside quotes is
# left alone.
_expand-shortcut() {
  local word="${LBUFFER##*[[:space:];|&()]}"
  [[ -n $word && -n ${SHORTCUT[$word]} ]] || return
  local before="${LBUFFER[1,$(( $#LBUFFER - $#word ))]}"
  local trimmed="$before"
  while [[ $trimmed == *[[:space:]] ]]; do trimmed="${trimmed[1,-2]}"; done
  case "$trimmed" in
    ""|*\;|*\||*\&|*\(|*\{) ;;                            # start of a command
    sudo|doas|command|exec|nohup|builtin|time) ;;         # right after one of these
    *) return ;;
  esac
  LBUFFER="${before}${SHORTCUT[$word]}"
  _shortcut_from_abbreviation=1
}
_self-insert-expand() { _expand-shortcut; zle self-insert }
_accept-line-expand() { _expand-shortcut; zle accept-line }
zle -N _self-insert-expand
zle -N _accept-line-expand
bindkey ' ' _self-insert-expand
bindkey '^M' _accept-line-expand

# ── The cheat-sheet rows ──────────────────────────────────────────────────
group "Shell keys"
list "Tab" "" "complete a name; ↑ ↓ choose when there are several"
list "↑ / ↓" "" "history, starting with what you already typed"
list "⌃R" "fzf" "fuzzy-search everything you ever typed"
list "⌃T" "fzf" "fuzzy-find a file and insert its path"
list "⌥C" "fzf" "fuzzy-find a folder and enter it"
list "⌃X ⌃E" "" "edit the command line in your editor"
list "⌃S" "" "add or remove sudo in front of the command"
list "⌃Z" "" "suspend a running program; press again to bring it back"
list "⌃L" "" "clear the screen, prompt stays"
list "⌃_" "" "undo"
list "⌃A / ⌃E" "" "jump to the start / end of the line"
list "⌃W" "" "delete the word before the cursor"
list "⌃Y" "" "paste back what was deleted"
list "⌥← / ⌥→" "" "move by word"
list "⌥⌫" "" "delete the word before the cursor"
list "⌥." "" "insert the last argument of the previous command"
list "End" "" "accept the grey suggestion"
list "⌃J" "" "new line, without running the command yet"
list "⌃C" "" "cancel the current line"

group "iTerm2 keys"
list "⌘T / ⌘W / ⌘N" "" "new tab / close / new window"
list "⌘D / ⇧⌘D" "" "split to the right / split below"
list "⌘← / ⌘→" "" "previous / next pane"
list "⌃⇥ / ⇧⌃⇥" "" "next / previous tab"
list "⇧⌘← / ⇧⌘→" "" "move the tab left / right"
list "⇧⌘." "" "maximise the current pane, press again to undo"
list "⌘↑ / ⌘↓" "" "scroll up / down one line"
list "⌘K" "" "clear everything that has scrolled past"
list "⌘F" "" "search the screen"
list "⌘;" "" "autocomplete a word from what is on screen"
list "⇧⌘H" "" "paste history"
list "⌥⌘I" "" "type into every pane at once; press again to stop"
list "⌘+ / ⌘-" "" "bigger / smaller text"
list "⇧⌘P" "" "command palette: search every iTerm2 action"
list "Profiles menu" "" "Tokyo Night and Dracula open a window in another colour theme"
