#!/usr/bin/env python3
"""Run a single explicit CLI request locally, outside the shared queue."""
import argparse
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile

FLAGS = {
    "grok": ["--permission-mode", "plan", "--no-subagents", "--no-memory", "--disable-web-search"],
    "gemini": ["--approval-mode", "plan"],
    "zcode": ["--mode", "plan", "--workflow-mode", "disabled"],
}


def run(name, prompt=None, timeout=15):
    binary = shutil.which(name)
    if not binary:
        print(f"{name}: command not found", file=sys.stderr)
        return 127
    if os.name == "nt" and binary.lower().endswith((".bat", ".cmd")) and prompt is not None:
        print("Use the native CLI directly. Batch launchers cannot safely forward arbitrary prompts.", file=sys.stderr)
        return 126
    args = ["--version"] if prompt is None else [*FLAGS[name], "-p", prompt]
    with tempfile.TemporaryDirectory(prefix="orchestra-") as work:
        try:
            with subprocess.Popen([str(Path(binary).absolute()), *args], cwd=work,
                                  stdin=subprocess.DEVNULL, start_new_session=os.name != "nt") as proc:
                try:
                    return proc.wait(timeout=timeout)
                except (subprocess.TimeoutExpired, KeyboardInterrupt) as exc:
                    try:
                        if os.name == "nt":
                            proc.kill()
                        else:
                            os.killpg(proc.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                    print(f"{name}: request stopped, no retry", file=sys.stderr)
                    return 124 if isinstance(exc, subprocess.TimeoutExpired) else 130
        except OSError as exc:
            print(f"{name}: {exc.strerror}", file=sys.stderr)
            return 126


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["check", *FLAGS])
    parser.add_argument("prompt", nargs="?", help="text or - for stdin")
    parser.add_argument("--wait", type=int, default=180, help="timeout in seconds")
    args = parser.parse_args()
    if args.target == "check":
        if args.prompt is not None:
            parser.error("check takes no prompt")
        results = []
        for name in FLAGS:
            print(name, flush=True)
            results.append(run(name))
        return int(any(results))
    if args.wait < 1:
        parser.error("--wait must be positive")
    prompt = sys.stdin.read() if args.prompt == "-" else args.prompt
    if not prompt or not prompt.strip() or "\0" in prompt:
        parser.error("provide a nonempty text prompt")
    return run(args.target, "Answer in text only. Do not use tools.\n" + prompt, args.wait)


if __name__ == "__main__":
    sys.exit(main())
