#!/usr/bin/env python3
"""Build the iTerm2 profiles in profiles/ from the colour presets in colors/.

    python3 build-profiles.py

Every non-colour setting (font, status bar, Option key, …) lives in MAIN below,
so there is one place to change it. One profile is produced per colour preset;
the others inherit from "Main" and only override the colours.

The profiles are "dynamic profiles": iTerm2 reads them straight from the JSON
files and picks up changes immediately. To change the font size, edit FONT_SIZE
and re-run this script (or edit profiles/1-main.json by hand).
"""
import json
import pathlib
import plistlib

HERE = pathlib.Path(__file__).resolve().parent
COLORS = HERE / "colors"
OUT = HERE / "profiles"

FONT = "JetBrainsMonoNF-Regular"   # "JetBrainsMono NF" from the Nerd Font cask in the Brewfile
FONT_SIZE = 15

MAIN_GUID = "77824A48-C3DE-4E79-9014-CFC99FB57676"
PARENT_NAME = "Default"   # iTerm2's built-in profile, which every installation has

# Name -> (preset file, fixed Guid)
THEMES = {
    "Main": ("catppuccin-mocha.itermcolors", MAIN_GUID),
    "Tokyo Night": ("tokyo-night.itermcolors", "0862EE31-A445-4CAC-8577-FBE3EF8AC8C9"),
    "Dracula": ("dracula.itermcolors", "F7854BE3-3A0C-411B-A186-2C3EF7585B45"),
}

# "Main" names a parent profile on purpose. A dynamic profile without one
# inherits from the default profile — and when iTerm2 writes a profile back to
# its file (it does that for a profile changed in its Settings window), it
# leaves out every value that equals the parent's. If "Main" is the default
# profile and its own parent, that is every value it has: the file ends up with
# nothing but its name and Guid. Inheriting from "Default" instead keeps the
# settings in the file, whatever profile is the default one.

STATUS_BAR = {
    # Components iTerm2 draws in a bar at the bottom of every window.
    # Available too: iTermStatusBarCPUUtilizationComponent,
    # iTermStatusBarMemoryUtilizationComponent, iTermStatusBarBatteryComponent,
    # iTermStatusBarUsernameComponent, iTermStatusBarHostnameComponent,
    # iTermStatusBarJobComponent (the program that is running).
    "components": [
        {"class": "iTermStatusBarGitComponent", "configuration": {}},
        {"class": "iTermStatusBarWorkingDirectoryComponent", "configuration": {}},
        {"class": "iTermStatusBarSpringComponent", "configuration": {}},   # pushes what follows to the right
        {"class": "iTermStatusBarClockComponent",
         "configuration": {"format": "EEE d MMM  HH:mm", "localize": True}},
    ],
    "advanced configuration": {
        "remove empty components": True,
        "draw separator between status bar and terminal": False,
    },
}

MAIN = {
    "Name": "Main",
    "Guid": MAIN_GUID,
    "Dynamic Profile Tag": "dotfiles",
    "Dynamic Profile Parent Name": PARENT_NAME,

    # Text
    "Normal Font": f"{FONT} {FONT_SIZE}",
    "Non Ascii Font": f"{FONT} {FONT_SIZE}",
    "Use Non-ASCII Font": False,
    "ASCII Ligatures": True,
    "Non-ASCII Ligatures": True,
    "Use Italic Font": True,
    "Horizontal Spacing": 1.0,
    "Vertical Spacing": 1.0,

    # Window
    "Transparency": 0.0,
    "Blur": False,

    # Colours: one theme for both light and dark macOS appearance
    "Use Separate Colors for Light and Dark Mode": False,
    "Minimum Contrast": 0.0,

    # Terminal
    "Scrollback Lines": 10000,
    "Terminal Type": "xterm-256color",
    "Mouse Reporting": True,

    # Keys: left Option acts as Alt (⌥← ⌥→ ⌥⌫, ⌥C …); right Option still types symbols
    "Option Key Sends": 2,
    "Right Option Key Sends": 0,

    # Session
    "Close Sessions On End": True,
    "Show Status Bar": True,
    "Status Bar Layout": STATUS_BAR,
}


def load_colors(name):
    with open(COLORS / name, "rb") as f:
        return plistlib.load(f)


def write(name, number, profile):
    OUT.mkdir(exist_ok=True)
    path = OUT / f"{number}-{name.lower().replace(' ', '-')}.json"
    path.write_bytes((json.dumps({"Profiles": [profile]}, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))  # same bytes on every OS
    print(f"wrote {path.relative_to(HERE)}")


def main():
    for number, (name, (preset, guid)) in enumerate(THEMES.items(), start=1):
        colors = load_colors(preset)
        if name == "Main":
            write(name, number, {**MAIN, **colors})
        else:
            write(name, number, {
                "Name": name,
                "Guid": guid,
                "Dynamic Profile Tag": "dotfiles",
                "Dynamic Profile Parent GUID": MAIN_GUID,
                "Use Separate Colors for Light and Dark Mode": False,
                **colors,
            })


if __name__ == "__main__":
    main()
