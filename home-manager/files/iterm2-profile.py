"""Configure the iTerm2 Default profile for tmux and Alacritty's appearance."""

import plistlib
import subprocess
import sys
import tomllib
from pathlib import Path

DOMAIN = "com.googlecode.iterm2"
ANSI = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]


def srgb(value):
    red, green, blue = bytes.fromhex(value.removeprefix("#"))
    return {
        "Color Space": "sRGB",
        "Red Component": red / 255,
        "Green Component": green / 255,
        "Blue Component": blue / 255,
        "Alpha Component": 1.0,
    }


def appearance(config_path, theme_path, scrollback):
    config = tomllib.loads(config_path.read_text())
    colors = tomllib.loads(theme_path.read_text())["colors"]
    window = config["window"]
    # iTerm2 uses the macOS PostScript name for Cascadia Code NF Light.
    font = f"CascadiaCodeNF-Regular_Light {config['font']['size']}"
    settings = {
        "Normal Font": font,
        "Non Ascii Font": font,
        "Use Non-ASCII Font": False,
        "Columns": window["dimensions"]["columns"],
        "Rows": window["dimensions"]["lines"],
        "Transparency": round(1 - window["opacity"], 6),
        "Cursor Type": {"Block": 0, "Beam": 1, "Underline": 2}[config["cursor"]["style"]],
        "Scrollback Lines": scrollback,
        "Unlimited Scrollback": False,
        "Use Separate Colors for Light and Dark Mode": False,
        "Foreground Color": srgb(colors["primary"]["foreground"]),
        "Background Color": srgb(colors["primary"]["background"]),
        "Bold Color": srgb(colors["primary"]["foreground"]),
        "Cursor Color": srgb(colors["cursor"]["cursor"]),
        "Cursor Text Color": srgb(colors["cursor"]["text"]),
        "Selection Color": srgb(colors["selection"]["background"]),
        "Selected Text Color": srgb(colors["selection"]["text"]),
    }
    for offset, group in [(0, "normal"), (8, "bright")]:
        for index, name in enumerate(ANSI, offset):
            settings[f"Ansi {index} Color"] = srgb(colors[group][name])
    return settings


def apply(settings, domain=DOMAIN):
    defaults = "/usr/bin/defaults"
    data = subprocess.check_output([defaults, "export", domain, "-"])
    profiles = plistlib.loads(data).get("New Bookmarks", [])
    profile = next((p for p in profiles if p.get("Name") == "Default"), None)
    if profile is None:
        print("No iTerm2 Default profile yet. Skipping profile settings.")
        return
    if any(profile.get(k) != v for k, v in settings.items()):
        profile.update(settings)
        # Import only the profiles array, preserving the other profiles.
        subprocess.run(
            [defaults, "import", domain, "-"],
            input=plistlib.dumps({"New Bookmarks": profiles}),
            check=True,
        )


if __name__ == "__main__":
    settings = appearance(Path(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3]))
    # A login shell loads the Nix PATH for tmux and its plugins, then replaces itself.
    settings["Custom Command"] = "Yes"
    settings["Command"] = '/bin/zsh -lc "exec tmux -CC new-session -A -s console"'
    apply(settings)
