"""Checks the iTerm2 profiles in iterm2/profiles/.

They are what gives iTerm2 its look, and iTerm2 writes into them itself: a
profile changed in its Settings window is written back to its file. Twice that
left "Main" with nothing but its name. So the files are checked for being
complete, for inheriting from the right profile, and for being what the
builder makes. Nothing is started and nothing is changed.

    python3 tests/profiles_test.py
"""
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent
ITERM = REPO / "iterm2"
COLORS = ("Ansi 0 Color", "Ansi 7 Color", "Background Color", "Foreground Color", "Bold Color", "Cursor Color")
results = []


def check(name, ok, detail=""):
    results.append(bool(ok))
    print(f"{'PASS' if ok else 'FAIL'}  {name}" + (f"\n      {detail}" if not ok else ""))
    return ok


def main():
    profiles = []                                    # (file, profile)
    for path in sorted((ITERM / "profiles").glob("*.json")):
        try:
            found = json.loads(path.read_text(encoding="utf-8"))["Profiles"]
            ok = isinstance(found, list) and len(found) == 1 and isinstance(found[0], dict)
            detail = "" if ok else f"{len(found) if isinstance(found, list) else 'no'} profiles in the file"
        except (ValueError, KeyError, TypeError) as exc:
            found, ok, detail = [], False, repr(exc)
        if check(f"{path.name} holds one profile and is valid JSON", ok, detail):
            profiles.append((path, found[0]))

    guids = {}
    for path, profile in profiles:
        guids.setdefault(profile.get("Guid"), []).append(path.name)
    check("every profile has a Guid of its own",
          all(guid and len(files) == 1 for guid, files in guids.items()), repr(guids))

    for path, profile in profiles:
        missing = [key for key in COLORS if key not in profile]
        check(f"{profile.get('Name', path.name)} has its colours", not missing, f"missing: {missing}")

    mains = [(path, p) for path, p in profiles if p.get("Name") == "Main"]
    if not check("there is a profile named Main", bool(mains)):
        return finish()
    main_file, main_profile = mains[0]

    # The reason this test exists. iTerm2 takes the parent of a dynamic profile
    # without one to be the default profile, and when it writes a profile back
    # to its file it leaves out every value that equals the parent's. With Main
    # as the default profile and its own parent, that is everything it has.
    parent = main_profile.get("Dynamic Profile Parent Name") or main_profile.get("Dynamic Profile Parent GUID")
    check('"Main" names a parent profile that is not itself',
          bool(parent) and parent not in ("Main", main_profile.get("Guid")),
          f"parent {parent!r}, own Guid {main_profile.get('Guid')!r}")
    check('"Main" has the font, the status bar and the Option keys',
          all(key in main_profile for key in ("Normal Font", "Show Status Bar", "Status Bar Layout",
                                              "Option Key Sends", "Scrollback Lines", "Terminal Type")),
          ", ".join(sorted(main_profile)))

    for path, profile in profiles:
        if profile is main_profile:
            continue
        check(f'"{profile.get("Name")}" inherits from Main',
              profile.get("Dynamic Profile Parent GUID") == main_profile.get("Guid"), repr(profile.get("Name")))
        # iTerm2 loads the files in alphabetical order, and a parent has to be there first.
        check(f'…and {path.name} loads after {main_file.name}', path.name > main_file.name)

    # The files are built from the colour presets; the builder must still make them.
    scratch = tempfile.mkdtemp(prefix="dotfiles-profiles-")
    try:
        shutil.copytree(ITERM, pathlib.Path(scratch) / "iterm2")
        run = subprocess.run([sys.executable, "-I", "build-profiles.py"], cwd=pathlib.Path(scratch) / "iterm2",
                             capture_output=True, text=True)
        for path, _ in profiles:
            built = pathlib.Path(scratch) / "iterm2" / "profiles" / path.name
            same = run.returncode == 0 and built.exists() and built.read_bytes() == path.read_bytes()
            check(f"{path.name} is what iterm2/build-profiles.py makes", same, run.stderr.strip()[-300:])
    finally:
        shutil.rmtree(scratch, ignore_errors=True)
    finish()


def finish():
    print(f"\n{sum(results)}/{len(results)} checks passed")
    sys.exit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
