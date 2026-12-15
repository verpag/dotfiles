#!/usr/bin/env python3
"""Route kod and konsept through AI-Orchestrator or run a named CLI."""
import argparse
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import sys

FLAGS = {
    "agy": ["--mode", "plan", "--sandbox", "--disable-slash-commands"],
    "grok": ["--permission-mode", "plan", "--no-subagents", "--no-memory", "--disable-web-search"],
    "gemini": ["--approval-mode", "plan"],
    "zcode": ["--mode", "plan", "--workflow-mode", "disabled"],
}


def run(name, prompt=None, timeout=15):
    if os.name == "nt" and name == "zcode":
        os.environ.setdefault("ZCODE_BUILTIN_PROVIDER_CONFIG_FILE", str(Path(os.environ["ProgramFiles"]) / "ZCode/resources/config/provider/zcode-builtin.json"))
    if os.name == "nt" and name in ("gemini", "zcode"):
        # Bypass cmd.exe and the ZCode desktop launcher for single requests.
        binary = shutil.which("node.exe")
        if name == "gemini":
            entry = Path(os.environ["APPDATA"]) / "npm/node_modules/@google/gemini-cli/bundle/gemini.js"
        else:
            entry = Path(os.environ["ProgramFiles"]) / "ZCode/resources/glm/zcode.cjs"
        if not entry.is_file():
            print(f"{name}: CLI entry not found", file=sys.stderr)
            return 127
        extra = [str(entry)]
    else:
        binary = shutil.which(name)
        extra = []
    if not binary or binary.lower().endswith((".bat", ".cmd")):
        print(f"{name}: executable not found", file=sys.stderr)
        return 127
    args = ["--version"] if prompt is None else [*FLAGS[name], "-p", prompt]
    with tempfile.TemporaryDirectory(prefix="orchestra-") as work:
        try:
            with subprocess.Popen([str(Path(binary).absolute()), *extra, *args], cwd=work,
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
    if sys.argv[1:2] and sys.argv[1] in ("kod", "konsept", "agy"):
        root = os.environ.get("ORCHESTRA_HOME")
        roots = [Path(root)] if root else ([Path("C:/AI-Orchestrator")] if os.name == "nt" else []) + [Path.home() / "AI-Orchestrator", Path("/mnt/c/AI-Orchestrator")]
        for folder in roots:
            router = folder / "tools" / "roles.py"
            if router.is_file():
                return subprocess.call([sys.executable, str(router), *sys.argv[1:]])
        print("AI-Orchestrator/tools/roles.py missing. Check ORCHESTRA_HOME.", file=sys.stderr)
        return 1
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["check", "kod", "konsept", *FLAGS])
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
