"""Drive the shell configuration through a real pseudo-terminal.

It starts zsh with this repository's configuration in a throwaway home folder,
sends keystrokes the way a terminal would and checks what comes back — so the
abbreviation expansion, the widgets and the prompt are exercised for real.
Your own files and history are not touched.

    python3 tests/pty_test.py                 everything has plain symbols
    TERM_PROGRAM=iTerm.app python3 tests/pty_test.py    ... with icons

A scratch folder is created in the system temp folder and removed afterwards.
"""
import atexit
import os
import fcntl
import pathlib
import pty
import re
import select
import shutil
import struct
import subprocess
import sys
import tempfile
import termios
import time

REPO = pathlib.Path(__file__).resolve().parent.parent      # the dotfiles folder
BASE = tempfile.mkdtemp(prefix="dotfiles-test-")            # scratch: ZDOTDIR, HOME, a git repo
atexit.register(shutil.rmtree, BASE, ignore_errors=True)
ICONS = os.environ.get("TERM_PROGRAM") == "iTerm.app"   # run once with and once without this
RUBY = shutil.which("ruby") is not None
PUA = re.compile(r"[\ue000-\uf8ff\U000f0000-\U000ffffd]")   # the character range Nerd Font icons live in
PROMPT = "❯"
raw = []
results = []


def setup():
    shutil.rmtree(BASE, ignore_errors=True)
    os.makedirs(f"{BASE}/home")
    repo = f"{BASE}/repo"
    os.makedirs(f"{repo}/src")
    env = dict(os.environ, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_SYSTEM="/dev/null")
    g = ["git", "-c", "init.defaultBranch=main", "-c", "user.name=t", "-c", "user.email=t@example.com"]
    subprocess.run(g + ["init", "-q"], cwd=repo, env=env, capture_output=True)
    open(f"{repo}/README.md", "w").write("# demo\n")
    open(f"{repo}/.hidden", "w").write("x\n")
    subprocess.run(g + ["add", "README.md"], cwd=repo, env=env, capture_output=True)
    subprocess.run(g + ["commit", "-q", "-m", "first commit"], cwd=repo, env=env, capture_output=True)
    open(f"{repo}/README.md", "a").write("more\n")          # modified, unstaged
    open(f"{repo}/notes.txt", "w").write("to be staged\n")
    open(f"{repo}/src/new.js", "w").write("console.log(1)\n")  # untracked
    os.makedirs(f"{BASE}/gemapp")
    open(f"{BASE}/gemapp/Gemfile", "w").write('source "https://rubygems.org"\n')
    subprocess.run(g + ["add", "notes.txt"], cwd=repo, env=env, capture_output=True)   # staged
    with open(f"{BASE}/.zshrc", "w") as f:
        f.write(f'source "{REPO}/zsh/zshrc"\n')
    # Homebrew's programs live in /opt/homebrew/bin on Apple silicon.
    prefix = "/opt/homebrew" if os.path.isdir("/opt/homebrew/bin") else "/usr/local"
    with open(f"{BASE}/.zprofile", "w") as f:
        f.write(f'export PATH="{prefix}/bin:{prefix}/sbin:$PATH"\n'
                f'export HOMEBREW_PREFIX="{prefix}"\nfpath[1,0]="{prefix}/share/zsh/site-functions"\n')
    return repo


class Shell:
    def __init__(self, cwd, term="xterm-256color"):
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            env = dict(
                os.environ,
                HOME=f"{BASE}/home",
                ZDOTDIR=BASE,
                TERM=term,
                COLORTERM="truecolor",
                LANG="en_US.UTF-8",
            )
            env.pop("HISTFILE", None)
            os.environ.clear()
            os.environ.update(env)
            os.chdir(cwd)
            os.execvp("zsh", ["zsh", "-l", "-i"])
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 45, 120, 0, 0))
        self.buf = ""

    def _read(self, seconds):
        out = b""
        end = time.time() + seconds
        while time.time() < end:
            r, _, _ = select.select([self.fd], [], [], max(0, end - time.time()))
            if r:
                try:
                    chunk = os.read(self.fd, 65536)
                except OSError:
                    break
                if not chunk:
                    break
                out += chunk
        text = out.decode("utf-8", "replace")
        raw.append(text)
        self.buf += text
        return text

    def send(self, keys, settle=0.5):
        self.buf = ""
        os.write(self.fd, keys.encode("utf-8"))
        return self._read(settle)

    def expect(self, pattern, timeout=8.0):
        """Wait until `pattern` appears in the text output since the last send."""
        rx = re.compile(pattern, re.S)
        end = time.time() + timeout
        while True:
            v = visible(self.buf)
            m = rx.search(v)
            if m:
                return v
            if time.time() > end:
                return v
            self._read(0.2)

    def prompt(self, timeout=10.0):
        return self.expect(r"❯\s*$", timeout)

    def at_prompt(self, name, timeout=10.0):
        v = self.prompt(timeout)
        check(name, re.search(r"❯\s*$", v) is not None, tail(v))
        return v

    def seen(self, settle=0.4):
        """Everything drawn since the last key, with cursor moves and erased text removed."""
        self._read(settle)
        return visible(self.buf)

    def run(self, cmd, timeout=10.0):
        """Type a command, press Enter, wait for the next prompt. Returns its output."""
        self.send(cmd + "\r", 0.2)
        v = self.prompt(timeout)
        return v

    def close(self):
        try:
            os.write(self.fd, b"\x03exit\r")
            self._read(0.6)
        except OSError:
            pass
        try:
            os.kill(self.pid, 9)
        except ProcessLookupError:
            pass
        try:
            os.waitpid(self.pid, 0)
        except ChildProcessError:
            pass
        os.close(self.fd)


STRIP = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b\][^\x07]*\x07|\x1b[()][0-9A-B]|\x1b[=>]")
BACKSPACE = re.compile(r".\x08")       # a character followed by backspace was erased


def visible(text):
    return BACKSPACE.sub("", STRIP.sub("", text)).replace("\x08", "")


def tail(text, n=420):
    return repr(text[-n:])


def check(name, ok, detail=""):
    results.append(bool(ok))
    print(f"{'PASS' if ok else 'FAIL'}  {name}" + (f"\n      {detail}" if not ok else ""))


def main():
    print(f"mode: {'icons (iTerm2)' if ICONS else 'plain (other terminals)'}")
    repo = setup()
    sh = Shell(repo)
    v = sh.prompt(12)
    first_raw = sh.buf
    check("shell starts and shows the prompt", re.search(r"❯\s*$", v) is not None, tail(v, 900))
    check("no error or warning at start", not re.search(r"error|not found|compinit|can't change|no matches|bad pattern|WARN", v, re.I), tail(v, 900))
    lines = [x for x in v.splitlines() if x.strip()]
    info = lines[-2] if len(lines) >= 2 else ""
    check("prompt shows folder, branch and git counts", "repo" in info and "main" in info and re.search(r"\( !1 \+1 \?2 \)", info) is not None, repr(info))
    print("      prompt:", info.strip())
    check("no language versions outside a project", " via " not in info, repr(info))
    check("prompt has icons only where the font has them", bool(PUA.search(first_raw)) == ICONS, repr(first_raw[-200:]))

    # ── abbreviations ──────────────────────────────────────────────────────
    sh.send("gs ")
    v = sh.seen()
    check("`gs` + Space expands to `git status -sb` on the command line", "git status -sb" in v, tail(sh.buf))
    sh.send("\x15", 0.3)                                   # Ctrl-U clears the line

    v = sh.run("echo gs")
    check("no expansion in argument position", re.search(r"^\s*gs\s*$", v, re.M) is not None, tail(v, 500))
    sh.send('\x15echo "gs ', 0.4)
    v = sh.seen()
    check("no expansion inside quotes", 'echo "gs' in v and "git status" not in v, tail(sh.buf))
    sh.send('\x15', 0.3)

    sh.send("sudo ga\x1b[C ", 0.8)                          # type, End (nothing to accept), Space
    v = sh.seen()
    check("expansion right after sudo", "sudogitadd" in v.replace(" ", "").replace("\r", ""), tail(sh.buf))
    sh.send("\x15", 0.3)

    v = sh.run("echo one && ll")
    check("expansion after &&", re.search(r"^\s*one\s*$", v, re.M) is not None and ".hidden" in v, tail(v, 900))

    v = sh.run("gsw")
    check("`gsw` + Enter expands and runs `git switch`", "git switch" in v and "missing branch" in v.lower(), tail(v, 700))

    # ── typing hints ───────────────────────────────────────────────────────
    v = sh.run("git add --all")
    check("typing the long command shows the 💡 hint", "💡" in v and "gaa" in v and "is a shortcut for", tail(v, 700))
    sh.run("hints off")
    v = sh.run("git add --all")
    check("`hints off` silences the hint", "💡" not in v, tail(v, 700))
    sh.run("hints on")
    v = sh.run("gaa")
    check("no hint when the command came from an abbreviation", "git add --all" in v and "💡" not in v, tail(v, 700))

    # ── Ctrl-S ─────────────────────────────────────────────────────────────
    sh.send("ls\x13", 0.5)
    v = sh.seen()
    check("Ctrl-S puts sudo in front", "sudo ls" in v and "❯ sudo" not in v, tail(sh.buf))
    sh.send("\x13", 0.5)
    v = sh.seen()
    check("Ctrl-S takes it away again", "sudo" not in v.split("❯")[-1], tail(sh.buf))
    sh.send("\x15", 0.3)

    # ── history ────────────────────────────────────────────────────────────
    sh.run("echo history-abcdef")
    sh.send("echo his\x1b[A\r", 0.8)
    v = sh.prompt()
    check("↑ completes from history by prefix", re.search(r"^\s*history-abcdef\s*$", v, re.M) is not None, tail(v, 500))

    # ── End accepts the grey suggestion ────────────────────────────────────
    sh.run("echo suggestion-test-123")
    sh.send("echo su", 1.5)
    v = sh.seen()
    check("grey suggestion appears while typing", "ggestion-test-123" in v.replace(" ", ""), tail(sh.buf))
    sh.send("\x1b[F", 0.6)
    v = sh.run("")
    check("the accepted suggestion runs", re.search(r"^\s*suggestion-test-123\s*$", v, re.M) is not None, tail(v, 500))

    # ── Ctrl-Z ─────────────────────────────────────────────────────────────
    sh.send("sleep 30\r", 1.0)
    sh.send("\x1a", 0.2)
    v = sh.prompt(5)
    check("Ctrl-Z suspends a running program and returns to the prompt", "suspended" in v and re.search(r"❯\s*$", v) is not None, tail(v, 500))
    check("the prompt does not show a failure after suspending", "✘" not in v, tail(v, 500))
    sh.send("\x1a", 0.3)
    v = sh.expect(r"fg", 5)
    check("Ctrl-Z at the prompt brings it back with fg", "continued" in v and not re.search(r"❯\s*$", v), tail(v, 500))
    sh.send("\x03", 0.3)
    v = sh.prompt(5)
    check("Ctrl-C interrupts the resumed program", re.search(r"❯\s*$", v) is not None, tail(v, 500))

    # ── listings and the cheat sheet ───────────────────────────────────────
    v = sh.run("ls")
    check("listings have icons only where the font has them", bool(PUA.search(sh.buf)) == ICONS, "")
    check("bare `ls` is the detailed eza listing with git status", "README.md" in v and "notes.txt" in v and "src" in v and "M-" in v and "seconds" in v and "bytes" not in v, tail(v, 700))
    print("      " + "\n      ".join(x for x in v.splitlines() if "seconds" in x)[:600])
    v = sh.run("ls -1")
    lines = [x for x in v.splitlines() if x.strip()]
    check("`ls` with arguments is the ordinary ls", ["README.md", "notes.txt", "src"] == sorted(x for x in lines if x in ("README.md", "notes.txt", "src")) and "seconds" not in v, repr(lines))
    v = sh.run("ll")
    check("`ll` includes hidden files", ".hidden" in v and ".git" in v, tail(v, 700))
    v = sh.run("lt")
    check("`lt` draws a tree", "├──" in v or "└──" in v, tail(v, 700))
    v = sh.run("ls < /dev/null")
    check("a listing does not disappear when the input is not a terminal", "README.md" in v and "notes.txt" in v, tail(v, 700))
    v = sh.run("brief")
    check("`brief` shows git summary and listing", "first commit" in v and "main" in v and "README.md" in v, tail(v, 700))
    v = sh.run("cheat git")
    check("`cheat git` lists the git shortcuts", "gunstage" in v and "gsw" in v and "shorthand for git" in v, tail(v, 900))
    v = sh.run("cheat keys")
    check("`cheat keys` lists keyboard shortcuts", "Shell keys" in v and "iTerm2 keys" in v and "⌃R" in v, tail(v, 900))
    v = sh.run("cheat xyzzy")
    check("unknown search word gives a friendly message", "Nothing matches" in v and "xyzzy" in v, tail(v, 500))

    # ── going up, and auto-cd ───────────────────────────────────────────────
    def where():                       # the folder the shell is in now
        return sh.run('print -r -- "HERE:$PWD"')

    real = os.path.realpath(BASE)      # the shell starts in the folder under its physical name (/private/var/…)
    v = where()
    check("the test knows where it is", f"HERE:{real}/repo" in v, tail(v, 400))
    v = sh.run("..")
    v = where()
    check("`..` goes up one folder", f"HERE:{real}" in v, tail(v, 400))
    sh.run(f"cd {repo}/src")
    v = sh.run("...")
    v = where()
    check("`...` goes up two folders", f"HERE:{BASE}" in v, tail(v, 400))
    sh.run(f"cd {repo}/src")
    v = sh.run("....")
    v = where()
    check("`....` goes up three folders", f"HERE:{os.path.dirname(BASE)}" in v, tail(v, 400))
    sh.run(f"cd {repo}")
    v = sh.run("src")                  # a folder name as the command
    v = where()
    check("a folder name typed as a command enters it", f"HERE:{repo}/src" in v, tail(v, 600))
    sh.run(f"cd {repo}")

    # ── fzf ────────────────────────────────────────────────────────────────
    sh.send("\x12", 0.3)
    v = sh.expect(r"History >|history", 8)
    check("Ctrl-R opens the fzf history search", re.search(r"\d+/\d+", v) is not None and "cheat keys" in v, tail(v, 900))
    sh.send("\x1b", 0.5)
    v = sh.prompt(5)
    check("Esc leaves fzf and restores the line", re.search(r"❯\s*$", v) is not None, tail(v, 400))

    v = sh.run("z --help")
    check("zoxide `z` is available", "Usage" in v or "zoxide" in v, tail(v, 500))
    v = sh.run("dot")
    check("`dot` goes to the dotfiles folder",
          re.search(r"^\S*dotfiles( on \S+)?( \( [^)]* \))?\s*$", v, re.M) is not None, tail(v, 500))   # clean or not
    if RUBY:
        v = sh.run(f"cd {BASE}/gemapp")
        lines = [x for x in v.splitlines() if x.strip()]
        info = lines[-2] if len(lines) >= 2 else ""
        check("the Ruby version shows inside a Ruby project", re.search(r"via (?:💎 |ruby )?v\d", info) is not None, repr(info))
        v = sh.run(f"cd {repo}")
        lines = [x for x in v.splitlines() if x.strip()]
        info = lines[-2] if len(lines) >= 2 else ""
        check("…and not in a project that is not Ruby", " via " not in info, repr(info))

    # ── under TERM=dumb, which is how tools and editors start shells ───────
    dumb = Shell(repo, term="dumb")
    v = dumb.send("echo dumb-terminal-test\r", 1.5)
    check("the prompt stays out of the way under TERM=dumb, without an error",
          "dumb-terminal-test" in v and not re.search(r"ERROR|starship::print", v), tail(v, 600))
    dumb.close()

    sh.close()
    print(f"\n{sum(results)}/{len(results)} checks passed ({'icons' if ICONS else 'plain'} mode)")
    sys.exit(0 if all(results) else 1)


try:
    main()
except Exception as exc:  # show what the terminal looked like when a check blew up
    print("ERROR:", repr(exc))
    print(tail(visible("".join(raw)), 3000))
    sys.exit(2)
