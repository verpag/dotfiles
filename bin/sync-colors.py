#!/usr/bin/env python3
"""Fast-forward the paired Mac and WSL checkouts. No automatic commits."""
import datetime
import fcntl
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys

BRANCH = "sync/terminal-20261215"
PEER = "colors-wsl"
URL = PEER + ":dotfiles"
SSH = ["ssh", "-oBatchMode=yes", "-oStrictHostKeyChecking=yes", "-oConnectTimeout=8",
       "-oServerAliveInterval=10", "-oServerAliveCountMax=2"]
# Both repositories must be on the configured branch with a clean work tree.
CHECK = """
set -eu
test "$(git symbolic-ref --short HEAD)" = "$1" || exit 21
changes=$(git status --porcelain --untracked-files=normal)
test -z "$changes" || exit 22
for marker in MERGE_HEAD REVERT_HEAD CHERRY_PICK_HEAD rebase-merge rebase-apply BISECT_LOG index.lock; do
    test ! -e "$(git rev-parse --git-path "$marker")" || exit 23
done
"""
APPLY = """
test "$(git rev-parse HEAD)" = "$2" || exit 24
git merge --ff-only --no-overwrite-ignore --quiet "$3"
test "$(git rev-parse HEAD)" = "$3"
"""


def call(cmd, payload=None):
    result = subprocess.run(cmd, input=payload or "", text=True, capture_output=True,
                            timeout=65, check=True)
    return result.stdout.strip()


def checkout(remote, old=None, new=None):
    args = [BRANCH]
    body = CHECK
    if old:
        args += [old, new]
        body += APPLY
    body += "\ngit rev-parse HEAD\n"
    cmd = ["sh", "-s", "--", *args]
    if remote:
        cmd = SSH + [PEER, "cd ~/dotfiles && " + shlex.join(cmd)]
    head = call(cmd, body).splitlines()[-1]
    if not re.fullmatch("[a-f0-9]{40}", head):
        raise RuntimeError("unexpected commit ID")
    return head


def git(*args):
    return call(["git", *args])


def sync(check=False):
    if git("remote", "get-url", "colors") != URL or git("remote", "get-url", "--push", "colors") != URL:
        raise RuntimeError("unexpected colors remote")
    mac, colors = checkout(False), checkout(True)
    if mac == colors:
        return "equal " + mac[:12]
    target = "refs/remotes/colors/" + BRANCH
    git("fetch", "--no-tags", "--no-recurse-submodules", "colors",
        "refs/heads/" + BRANCH + ":" + target)
    if git("rev-parse", target) != colors:
        raise RuntimeError("peer changed during fetch")
    base = git("merge-base", mac, colors)
    if base not in (mac, colors):
        raise RuntimeError("divergent commits, manual merge required")
    if check:
        return "Mac ahead" if base == colors else "COLORS ahead"
    if base == mac:
        checkout(False, mac, colors)
    else:
        # Transfer into a temporary ref. Never push over a checked-out branch.
        ref = "refs/dotfiles/incoming/" + mac
        git("push", "--no-follow-tags", "--recurse-submodules=no", "colors", mac + ":" + ref)
        checkout(True, colors, mac)
        call(SSH + [PEER, "cd ~/dotfiles && git update-ref -d " + ref + " " + mac])
        git("update-ref", target, mac, colors)
    left, right = checkout(False), checkout(True)
    if left != right:
        raise RuntimeError("changed during sync")
    return "updated " + ("Mac " if base == mac else "COLORS ") + left[:12]


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--check"]):
        sys.exit("Usage: sync-colors.py [--check]")
    os.chdir(Path.home() / "dotfiles")
    os.environ.update(GIT_SSH_COMMAND=shlex.join(SSH), GIT_TERMINAL_PROMPT="0")
    folder = Path.home() / ".local/state/dotfiles"
    folder.mkdir(parents=True, exist_ok=True)
    with (folder / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        code = 0
        try:
            message = sync("--check" in sys.argv)
        except subprocess.CalledProcessError as error:
            code = 1
            message = {21: "different branch", 22: "uncommitted changes", 23: "Git operation in progress",
                       24: "HEAD changed", 255: "SSH unavailable"}.get(error.returncode, "Git or SSH error")
            message = "paused: " + message
        except (RuntimeError, subprocess.TimeoutExpired, OSError) as error:
            code = 1
            message = "paused: " + (str(error) if isinstance(error, RuntimeError) else type(error).__name__)
        status = datetime.datetime.now().astimezone().isoformat(timespec="seconds") + " " + message
        tmp = folder / "status.tmp"
        tmp.write_text(status + "\n")
        tmp.replace(folder / "status")
        print(status)
        sys.exit(code)
