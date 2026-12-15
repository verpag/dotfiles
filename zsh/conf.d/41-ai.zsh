# Credentials stay with the native CLI on each machine.
typeset -U path
[[ -d "$HOME/.grok/bin" ]] && path+=("$HOME/.grok/bin")

orchestra() {
  local folder="${ORCHESTRA_HOME:-$HOME/AI-Orchestrator}"
  local script="${DOTFILES:-$HOME/dotfiles}/bin/orchestra.py"
  [[ -z $ORCHESTRA_HOME && ! -d $folder && -d /mnt/c/AI-Orchestrator ]] && folder=/mnt/c/AI-Orchestrator
  if (( $# == 0 )); then
    builtin cd -- "$folder"
  elif [[ $1 == check ]]; then
    ai status
  else
    command python3 "$script" "$@"
  fi
}

edit() { "${EDITOR:-nano}" "$@"; }
config() {
  local file
  case ${1:-shell} in
    shell|zshrc) file="$DOTFILES/zsh/zshrc" ;;
    local) file="$HOME/.zshrc.local" ;;
    ai) file="$DOTFILES/zsh/conf.d/41-ai.zsh" ;;
    prompt) file="${STARSHIP_CONFIG:-$DOTFILES/starship/plain.toml}" ;;
    *) print -u2 'config [shell|local|ai|prompt]'; return 2 ;;
  esac
  edit "$file"
}
zshrc() { config shell; }

ai() {
  emulate -L zsh
  local name key result
  case $1 in
    status)
      for name in codex claude grok agy gemini zcode; do
        result=${commands[$name]:-missing}
        if [[ $result != missing ]]; then
          case $name in
            agy) if (cd "$HOME" && command agy login --status) &>/dev/null; then result+=' (signed in)'; else result+=' (ai login agy)'; fi ;;
            gemini) result+=' (legacy CLI; personal Google login: ai login agy)' ;;
            codex) if command codex login status &>/dev/null; then result+=' (signed in)'; else result+=' (login unverified)'; fi ;;
            claude) if command claude auth status --json 2>/dev/null | grep -Eq '"loggedIn":[[:space:]]*true'; then result+=' (signed in)'; else result+=' (login unverified)'; fi ;;
            *) result+=' (login unverified)' ;;
          esac
        fi
        print -r -- "$name  $result"
      done ;;
    token)
      for key in OPENAI_API_KEY ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN XAI_API_KEY GEMINI_API_KEY GOOGLE_API_KEY ZAI_API_KEY ZHIPUAI_API_KEY; do
        if [[ -n ${(P)key} ]]; then print "$key set"; else print "$key unset"; fi
      done ;;
    login)
      case $2 in
        claude) command claude auth login ;;
        agy) (cd "$HOME" && command agy login) ;;
        codex|grok|zcode) command "$2" login ;;
        gemini) print -u2 'Personal Google account: ai login agy. For API/enterprise access, run gemini directly.'; return 2 ;;
        *) print -u2 'ai login codex|claude|grok|agy|zcode'; return 2 ;;
      esac ;;
    *) print -u2 'ai status | ai token | ai login NAME'; return 2 ;;
  esac
}

group "AI"
for _cli in codex claude grok agy gemini zcode; do
  list "$_cli" "$_cli" "start $_cli"
done
unset _cli
list "ai status" "" "check paths and supported login states"
list "ai token" "" "check environment variable presence only"
list "ai login NAME" "" "sign in locally using the provider CLI"
list "orchestra kod" "" "ZCode via the COLORS queue"
list "orchestra tutorial" "" "Offline guide for Orchestra and Infra"
list "orchestra konsept" "" "Antigravity CLI (agy), independent of Gemini CLI"
list "orchestra" "" "go to AI-Orchestrator"
list "config" "" "edit shell, local, ai or prompt"
list "edit FILE" "" "open a file in the editor"
