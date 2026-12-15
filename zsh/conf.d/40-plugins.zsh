# Integrations with external programs. Keep this file last: syntax
# highlighting has to be loaded after every other widget is defined.

function {
  local share="${HOMEBREW_PREFIX:-/opt/homebrew}/share"

  [[ -d "$share" ]] || share=/usr/share

  # fzf — fuzzy finder: ⌃R history, ⌃T files, ⌥C folders
  if [[ -t 0 ]] && (( $+commands[fzf] )); then
    export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border --info=inline"
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_CTRL_T_OPTS="--preview 'bat -n --color=always {} 2>/dev/null || eza --tree --color=always {} | head -200'"
    export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
    export FZF_ALT_C_OPTS="--preview 'eza --tree --color=always {} | head -200'"
    export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window up:3:wrap"
    if fzf --help 2>&1 | grep -q -- --zsh; then
      source <(fzf --zsh)
    elif [[ -r /usr/share/doc/fzf/examples/key-bindings.zsh ]]; then
      source /usr/share/doc/fzf/examples/key-bindings.zsh
    fi
  fi

  # zoxide — `z` learns your folders, `zi` picks one interactively
  (( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

  # Grey suggestions from your history while typing (accept with End)
  if [[ -o zle && -r "$share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
    ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=8"
    ZSH_AUTOSUGGEST_STRATEGY=(history)
    source "$share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  fi

  # Starship — the prompt: folder, git state, how long a command took, …
  # Not under TERM=dumb, which is how tools and editors start shells: Starship
  # refuses to draw a prompt there and prints an error instead.
  if [[ "$TERM" != dumb ]] && (( $+commands[starship] )); then
    # plain.toml is the same prompt without the icon characters.
    if (( DOTFILES_ICONS )); then export STARSHIP_CONFIG="$DOTFILES/starship/starship.toml"
    else export STARSHIP_CONFIG="$DOTFILES/starship/plain.toml"; fi
    eval "$(starship init zsh)"

    # A program suspended with Ctrl-Z makes the shell report exit code
    # 128+signal, which the prompt would show as a failure. Starship reads
    # that code in its own prompt hook, so clear it right after — only when
    # something really was suspended.
    _prompt_hide_suspend_status() {
      (( ${STARSHIP_CMD_STATUS:-0} > 128 )) && [[ "${(v)jobstates}" == *suspended* ]] &&
        unset STARSHIP_CMD_STATUS
      return 0
    }
    add-zsh-hook precmd _prompt_hide_suspend_status
  fi

  # Colours while typing. Always last.
  if [[ -o zle && -r "$share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
    source "$share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
  fi
}
