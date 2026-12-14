# Runs the helper functions and shortcuts in real commands, in a scratch
# folder. Your files, clipboard, history and settings are not touched.
#
#   zsh -ic 'source tests/functions.zsh'
#
# It has to run in a shell that has the dotfiles loaded, hence `zsh -ic`.
# Shortcuts that act on the whole Mac (lock, flushdns, showhidden, brewup),
# the clipboard (clip) and the Trash (trash) are not run here.

(( $+functions[brief] )) || {
  echo "Run this inside a shell that has the dotfiles loaded:"
  echo "  zsh -ic 'source tests/functions.zsh'"
  return 1
}

typeset -i total=0 failed=0
typeset -g esc=$'\x1b'
typeset -g json_line='  "a": 1'

t() {   # t <description> <shell code that must succeed>
  (( total++ ))
  local here="$PWD"
  if eval "$2" >/dev/null 2>&1; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %s\n' "$1"
    (( failed++ ))
  fi
  [[ -d "$here" ]] && cd -q -- "$here"   # what a test does to the folder stays with that test
}

out() { eval "$*" 2>/dev/null; }   # the output of a command, without its errors (eval: aliases must expand)

tmp="${TMPDIR:-/tmp}"; tmp="${tmp%/}"
scratch="$(mktemp -d "$tmp/dotfiles-functions.XXXXXX")"
trap 'unset HISTFILE; rm -rf "$scratch"' EXIT   # no history file, so nothing is saved on the way out
HISTFILE="$scratch/history"          # keep the test out of the real history
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
cd "$scratch"

# ── files and folders ─────────────────────────────────────────────────────
mkdir -p src/a/b/c/d
echo hello > src/a.txt

t "extract opens a .tar.gz completely" 'tar -czf arch.tar.gz src && rm -rf src && extract arch.tar.gz && [[ -f src/a.txt && -d src/a/b/c/d ]]'
t "extract opens a .tgz"               'tar -czf arch.tgz src && rm -rf src && extract arch.tgz && [[ -f src/a.txt ]]'
t "extract opens a .tar"               'tar -cf arch.tar src && rm -rf src && extract arch.tar && [[ -f src/a.txt ]]'
t "extract opens a .zip"               'zip -qr arch.zip src && rm -rf src && extract arch.zip && [[ -f src/a.txt ]]'
t "extract unpacks a plain .gz"        'echo data > note.txt && gzip note.txt && extract note.txt.gz && [[ $(<note.txt) == data ]]'
t "extract without a file explains itself and fails" 'extract; (( $? == 1 ))'

t ".. goes up one folder"              'cd "$scratch/src/a/b" && .. && [[ $PWD == "$scratch/src/a" ]]'
t "... goes up two folders"            'cd "$scratch/src/a/b/c/d" && ... && [[ $PWD == "$scratch/src/a/b" ]]'
t ".... goes up three folders"         'cd "$scratch/src/a/b/c/d" && .... && [[ $PWD == "$scratch/src/a" ]]'
t "mkcd creates a folder and enters it" 'mkcd brand/new && [[ $PWD == */brand/new ]]'
t "mkcd without a name explains itself" 'mkcd; (( $? == 1 ))'

t "lt draws two levels by default"     '(( $(out lt src | wc -l) == 4 )) && [[ "$(out lt src)" == *a.txt* ]]'
t "lt 4 goes deeper"                   '(( $(out lt 4 src | wc -l) == 6 ))'

echo x > file.txt
t "bak makes a dated copy"             'bak file.txt && copies=(file.txt.bak-*) && (( ${#copies} == 1 )) && [[ $(<"$copies[1]") == x ]]'
t "bak without a file explains itself" 'bak; (( $? == 1 ))'
t "duh lists every item with a size"   '[[ "$(out duh)" == *file.txt* && "$(out duh)" == *arch.tar* ]]'
t "big finds the largest files"        '[[ "$(out big src)" == *a.txt* ]]'

for listing in l la ll ldirs lnew lbig; do
  t "$listing runs and shows something" '[[ -n "$(out $listing)" ]]'
done
t "bare ls is the detailed listing"     '[[ "$(out ls)" == *file.txt* && "$(out ls)" != *bytes* ]]'
t "ls with arguments is the ordinary ls" '[[ "$(out ls -1 file.txt)" == file.txt ]]'
t "a listing is not empty when the input is not a terminal" '[[ -n "$(out l </dev/null)" && -n "$(out ls </dev/null)" && -n "$(out lt </dev/null)" ]]'

# ── search and inspection ─────────────────────────────────────────────────
print -rs -- "dotfiles-function-test-9f3k"             # a history line only this test knows
t "hgrep finds a word in the history"  '[[ "$(out hgrep dotfiles-function-test-9f3k)" == *dotfiles-function-test-9f3k* ]]'
t "psg finds a running program"        '[[ -n "$(out psg zsh)" ]]'
t "pj pretty-prints JSON"              '[[ "$(echo "{\"a\":1}" | out pj)" == *$json_line* ]]'
t "ports lists what is listening"      '[[ "$(out ports)" == *LISTEN* ]]'
t "port without a number explains itself" 'port; (( $? == 1 ))'

port=$(( 20000 + RANDOM % 20000 ))
srv "$port" 2>/dev/null & server=$!       # its messages would only be noise here
i=0                                        # wait for the server, for up to ten seconds
while (( i < 40 )) && ! curl -s -o /dev/null --max-time 1 "http://127.0.0.1:$port/file.txt"; do
  sleep 0.25; i=$(( i + 1 ))
done
t "srv serves the current folder"      '(( i < 40 )) && [[ "$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:$port/file.txt")" == 200 ]]'
t "port finds the server"              '[[ "$(out port $port)" == *ython* ]]'
kill "$server" $(lsof -ti "tcp:$port") 2>/dev/null
wait "$server" 2>/dev/null

# ── Python ────────────────────────────────────────────────────────────────
t "venv creates an environment and activates it" 'venv envtest >/dev/null && [[ $VIRTUAL_ENV == */envtest ]]'
t "voff deactivates it"                'voff && [[ -z $VIRTUAL_ENV ]]'
t "von activates it again"             'von envtest && [[ $VIRTUAL_ENV == */envtest ]]'
t "voff deactivates it again"          'voff && [[ -z $VIRTUAL_ENV ]]'
t "von on a missing environment explains itself" 'von; (( $? == 1 ))'
t "voff with nothing active says so"   '[[ "$(out voff)" == "no virtual environment is active." ]]'

# ── git ───────────────────────────────────────────────────────────────────
git init -q -b main repo
cd repo
echo a > a.txt
t "gs shows an untracked file"         '[[ "$(out gs)" == *\?\?*a.txt* ]]'
t "ga stages it"                       'ga a.txt && [[ "$(out gs)" == *A\ *a.txt* ]]'
t "gunstage takes it back"             'gunstage a.txt && [[ "$(out gs)" == *\?\?*a.txt* ]]'
t "gcm commits with a message"         'ga . && gcm first && [[ "$(out glog)" == *first* ]]'
t "gunstage works after a commit too"   'echo b >> a.txt && ga a.txt && gunstage a.txt && [[ "$(git status --porcelain)" == *" M a.txt"* ]]'
t "gsta puts a change aside"           'echo b >> a.txt && gsta && [[ -z "$(git status --porcelain)" ]]'
t "gstl lists the stash"               '[[ "$(out gstl)" == *stash@* ]]'
t "gstp brings it back"                'gstp && [[ "$(git status --porcelain)" == *"M a.txt"* ]]'
t "grs throws it away"                 'grs a.txt && [[ -z "$(git status --porcelain)" ]]'
t "gswc creates and switches branch"   'gswc feature && [[ $(git branch --show-current) == feature ]]'
t "gb lists the branches"              '[[ "$(out gb)" == *feature* ]]'
t "gsw switches back"                  'gsw main && [[ $(git branch --show-current) == main ]]'
t "gbd deletes the merged branch"      'gbd feature && [[ "$(out gb)" != *feature* ]]'
t "gsh shows the commit"               '[[ "$(out gsh)" == *a.txt* ]]'
t "gloga shows every branch"           '[[ "$(out gloga)" == *first* ]]'
t "grt jumps to the repository root"   'mkdir -p deep/er && cd deep/er && grt && [[ $PWD == "$(cd "$scratch/repo" && pwd -P)" ]]'
t "brief shows the branch, the log and the files" '[[ "$(out brief)" == *main* && "$(out brief)" == *first* && "$(out brief)" == *a.txt* ]]'

mkdir -p "$scratch/fresh"
git -C "$scratch/fresh" init -q -b main
t "brief in a repository without commits prints no error" 'cd "$scratch/fresh" && [[ -z "$(brief 2>&1 >/dev/null)" ]]'

# ── the dotfiles themselves ───────────────────────────────────────────────
t "dot goes to the dotfiles folder"    'dot && [[ $PWD == "$DOTFILES" ]]'
t "reload keeps the functions"         'reload && HISTFILE="$scratch/history" && (( $+functions[brief] ))'
t "reload does not repeat the cheat sheet" 'local n=$#CHEAT_ORDER; reload && HISTFILE="$scratch/history" && (( n > 0 && $#CHEAT_ORDER == n ))'
t "zc opens a file that exists"        'local EDITOR=ls; zc'
t "cheat writes plain text into a pipe" '[[ "$(out cheat git)" != *$esc* ]]'
t "cheat lists every shortcut"         '[[ "$(out cheat all)" == *gswc* && "$(out cheat all)" == *mkcd* ]]'

cd /
print -- "$(( total - failed ))/$total checks passed"
(( failed == 0 ))
