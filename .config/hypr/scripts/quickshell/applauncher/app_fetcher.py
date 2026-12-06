#!/usr/bin/env python3
import glob
import json
import os
import shlex


def extract_binary(exec_cmd: str) -> str:
    """Return the clean executable basename from a .desktop Exec value."""
    try:
        tokens = shlex.split(exec_cmd)
    except ValueError:
        tokens = exec_cmd.split()

    for token in tokens:
        if "=" in token and not token.startswith("/"):
            continue
        if token in ("env", "flatpak", "run"):
            continue
        return os.path.basename(token)
    return ""


def fetch_apps():
    apps = {}
    home = os.path.expanduser("~")

    # Expanded directories to catch Flatpaks, system apps, and Nix packages
    dirs = [
        "/usr/share/applications",
        "/usr/local/share/applications",
        f"{home}/.local/share/applications",
        "/var/lib/flatpak/exports/share/applications",
        f"{home}/.local/share/flatpak/exports/share/applications",
        f"{home}/.nix-profile/share/applications",
        "/run/current-system/sw/share/applications",
    ]

    for d in dirs:
        if not os.path.exists(d):
            continue

        for f in glob.glob(os.path.join(d, "**/*.desktop"), recursive=True):
            try:
                with open(f, encoding="utf-8") as file:
                    app = {
                        "name": "",
                        "exec": "",
                        "icon": "",
                        "genericName": "",
                        "comment": "",
                        "keywords": "",
                        "binary": "",
                    }
                    is_desktop = False
                    no_display = False

                    for line in file:
                        line = line.strip()
                        if line == "[Desktop Entry]":
                            is_desktop = True
                        elif line.startswith("["):
                            is_desktop = False

                        if is_desktop:
                            if line.startswith("Name=") and not app["name"]:
                                app["name"] = line[5:]
                            elif line.startswith("Exec=") and not app["exec"]:
                                # Strip %u, %f, and @@ placeholders
                                app["exec"] = line[5:].split(" %")[0].split(" @@")[0].strip()
                            elif line.startswith("Icon=") and not app["icon"]:
                                app["icon"] = line[5:]
                            elif line.startswith("GenericName=") and not app["genericName"]:
                                app["genericName"] = line[12:]
                            elif line.startswith("Comment=") and not app["comment"]:
                                app["comment"] = line[8:]
                            elif line.startswith("Keywords=") and not app["keywords"]:
                                app["keywords"] = line[9:].replace(";", " ").strip()
                            elif line.startswith(("NoDisplay=true", "NoDisplay=1", "Hidden=true")):
                                no_display = True

                    if app["name"] and app["exec"] and not no_display:
                        app["binary"] = extract_binary(app["exec"])
                        apps[app["name"]] = app
            except (OSError, UnicodeDecodeError):
                pass

    # Sort alphabetically and return as JSON
    res = list(apps.values())
    res.sort(key=lambda x: x["name"].lower())
    print(json.dumps(res))


if __name__ == "__main__":
    fetch_apps()
