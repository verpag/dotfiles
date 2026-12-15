# The cheat sheet (`cheat`) and the typing hints.
#
# The shortcuts themselves live in 20-shortcuts.zsh, written like this:
#
#   group "Git"
#   shortcut gs "git status -sb" "branch and changed files"
#
# One `shortcut` line does three things at once:
#   1. defines an alias, so `gs` runs `git status -sb`
#   2. registers an abbreviation: type `gs`, press Space, and the command
#      line expands into the full command
#   3. adds a row to the cheat sheet
#
# `list "name" "program" "what it does"` only adds a cheat-sheet row, for
# commands that are defined elsewhere. While `program` is not installed the
# row is left out of `cheat` (empty program = always shown).
#
# To add your own, use the same words in ~/.zshrc.local.

# Emptied first, so that `reload` does not list everything twice.
typeset -gA SHORTCUT=()    # name -> command
typeset -gA CHEAT_ROWS=()  # group -> rows, one per line: name ␟ program-or-command ␟ description
typeset -ga CHEAT_ORDER=() # groups, in display order
typeset -g CHEAT_SEP=$'\x1f'
typeset -g CHEAT_NL=$'\n'

# Colours that follow the terminal's palette.
typeset -g _C_BOLD=$'\e[1m' _C_RED=$'\e[31m' _C_GREEN=$'\e[32m' _C_YELLOW=$'\e[33m'
typeset -g _C_CYAN=$'\e[36m' _C_GRAY=$'\e[90m' _C_RESET=$'\e[0m'

group() {
  _group="$1"
  CHEAT_ORDER+=("$_group")
}

list() {
  CHEAT_ROWS[$_group]="${CHEAT_ROWS[$_group]+${CHEAT_ROWS[$_group]}$CHEAT_NL}$1$CHEAT_SEP$2$CHEAT_SEP$3"
}

shortcut() {
  local name="$1" cmd="$2" description="${3:-$2}"
  alias -- "${name}=${cmd}"
  SHORTCUT[$name]="$cmd"
  list "$name" "$cmd" "$description"
}

# Can this command run here? Empty means nothing to check; a first word that
# is not a plain name (an editor variable, a path, …) counts as available.
_available() {
  local word="${1%%[[:space:]]*}"
  [[ -z $word || -n ${word//[A-Za-z0-9_.-]/} ]] && return 0
  (( $+commands[$word] || $+functions[$word] || $+aliases[$word] || $+builtins[$word] ))
}

# cheat [word] — the cheat sheet. No argument lists the groups; a word shows
# one group or searches every row; `cheat all` shows everything.
cheat() {
  emulate -L zsh
  local query="${(j: :)@}" lc row
  local -a fields
  local needle="${(b)${(L)query}}"
  typeset -A selected count

  for lc in "${CHEAT_ORDER[@]}"; do
    [[ $needle == ai && $lc != AI ]] && continue
    for row in "${(@f)CHEAT_ROWS[$lc]}"; do
      fields=("${(@ps:$CHEAT_SEP:)row}")
      _available "$fields[2]" || continue
      if [[ -z $query || $needle == all || "${(L)lc} ${(L)row}" == *$needle* ]]; then
        selected[$lc]="${selected[$lc]+${selected[$lc]}$CHEAT_NL}$row"
        count[$lc]=$(( ${count[$lc]:-0} + 1 ))
      fi
    done
  done

  # Plain text when the output is going somewhere else (a file, another program).
  local bold=$_C_BOLD green=$_C_GREEN cyan=$_C_CYAN gray=$_C_GRAY red=$_C_RED reset=$_C_RESET
  [[ -t 1 ]] || bold="" green="" cyan="" gray="" red="" reset=""

  if [[ -z $query ]]; then
    print -r -- "${bold}Shortcuts${reset} — ${green}cheat <word>${reset} shows one group or searches all of them. ${green}cheat keys${reset} = keyboard."
    print
    for lc in "${CHEAT_ORDER[@]}"; do
      print -r -- "  ${green}${(r:18:)lc}${reset} ${gray}${count[$lc]:-0} items${reset}"
    done
    return
  fi

  if (( ! ${#selected} )); then
    print -r -- "${red}Nothing matches “${query}”${reset} — ${green}cheat${reset} lists the groups."
    return 1
  fi

  local width cwidth
  for lc in "${CHEAT_ORDER[@]}"; do
    [[ -n ${selected[$lc]} ]] || continue
    width=0 cwidth=0
    for row in "${(@f)selected[$lc]}"; do
      fields=("${(@ps:$CHEAT_SEP:)row}")
      (( ${#fields[1]} > width )) && width=${#fields[1]}
      (( ${#fields[2]} > cwidth )) && cwidth=${#fields[2]}
    done
    print -r -- "${CHEAT_NL}${bold}${lc}${reset}"
    for row in "${(@f)selected[$lc]}"; do
      fields=("${(@ps:$CHEAT_SEP:)row}")
      print -r -- "  ${green}${(r:$width:)fields[1]}${reset}  ${cyan}${(r:$cwidth:)fields[2]}${reset}${gray}  ${fields[3]}${reset}"
    done
  done
}

# ── Typing hints ──────────────────────────────────────────────────────────
# Typing out a command that has a shortcut shows a one-line reminder:
#   💡 gs  is a shortcut for  git status -sb
# `hints off` silences them for the current terminal.

typeset -gi _shortcut_hints=1
typeset -gi _shortcut_from_abbreviation=0

hints() {
  case "$1" in
    off) _shortcut_hints=0; echo "Typing hints are off for this terminal." ;;
    on)  _shortcut_hints=1; echo "Typing hints are on." ;;
    *)   echo "usage: hints on|off"; return 1 ;;
  esac
}

_shortcut_remind() {
  if (( _shortcut_from_abbreviation )); then
    _shortcut_from_abbreviation=0
    return
  fi
  (( _shortcut_hints )) || return
  local name match best="" best_name=""
  for name in "${(@k)SHORTCUT}"; do
    match="${SHORTCUT[$name]}"
    if [[ "$1" == "$match" || "$1" == "$match "[[:space:]]* ]] && (( ${#match} > ${#best} )); then
      best="$match" best_name="$name"
    fi
  done
  [[ -n $best ]] && print -r -- "${_C_YELLOW}💡 ${_C_GREEN}${best_name}${_C_RESET} is a shortcut for  ${_C_CYAN}${best}${_C_RESET}"
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec _shortcut_remind
