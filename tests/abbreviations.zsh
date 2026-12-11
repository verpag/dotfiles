# Where a shortcut expands, and where it must not.
#
#   zsh -f tests/abbreviations.zsh
#
# It feeds text to _expand-shortcut (from zsh/conf.d/30-keys.zsh) exactly as
# the command line holds it while you type: everything before the cursor.

typeset -A SHORTCUT=(gs "git status -sb" gaa "git add --all")
typeset -gi _shortcut_from_abbreviation=0
typeset -gi total=0 failed=0

# Lift the function out of the key-bindings file, which needs a real terminal.
here="${${(%):-%x}:A:h}"
tmp="${TMPDIR:-/tmp}/dotfiles-expand-shortcut.$$"
sed -n '/^_expand-shortcut() {/,/^}/p' "$here/../zsh/conf.d/30-keys.zsh" > "$tmp"
source "$tmp"
rm -f "$tmp"

t() {   # t <typed before the cursor> <what the line must become>
  (( total++ ))
  LBUFFER="$1"
  _shortcut_from_abbreviation=0
  _expand-shortcut
  if [[ "$LBUFFER" == "$2" ]]; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %-32s became %s (expected %s)\n' "$1" "$LBUFFER" "$2"
    (( failed++ ))
  fi
}

# ── in command position: expand ───────────────────────────────────────────
t 'gs'                    'git status -sb'
t '  gs'                  '  git status -sb'
t 'cd x && gs'            'cd x && git status -sb'
t 'make; gaa'             'make; git add --all'
t 'true | gaa'            'true | git add --all'
t '(gs'                   '(git status -sb'
t 'sudo gs'               'sudo git status -sb'
t 'time gaa'              'time git add --all'

# ── as an argument, inside quotes, or for something unknown: leave it alone ──
t 'echo gs'               'echo gs'
t 'echo "gs'              'echo "gs'
t "echo 'gs"              "echo 'gs"
t 'git commit -m "fix gs' 'git commit -m "fix gs'
t 'gsx'                   'gsx'
t 'git'                   'git'

print -- "$(( total - failed ))/$total checks passed"
(( failed == 0 ))
