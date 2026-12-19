#!/usr/local/bin/python3.12
"""Bind the HP programmable key in the current GNOME account."""
import argparse
from pathlib import Path

from gi.repository import Gio

SCHEMA = "org.gnome.settings-daemon.plugins.media-keys"
LIST = "custom-keybindings"
PATH = "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/hp-console/"
VALUES = {"name": "HP Console", "command": "/usr/local/bin/kgx", "binding": "XF86Launch2"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--remove", action="store_true")
    args = parser.parse_args()
    media = Gio.Settings.new(SCHEMA)
    paths = media.get_strv(LIST)
    schema = SCHEMA + ".custom-keybinding"
    key = Gio.Settings.new_with_path(schema, PATH)
    for field, value in VALUES.items():
        if key.get_string(field) not in ("", value):
            raise SystemExit(f"Existing hp-console {field} has been customized.")
    if args.remove:
        if PATH in paths and not media.set_strv(LIST, [p for p in paths if p != PATH]):
            raise SystemExit("Cannot remove GNOME shortcut")
        for field in VALUES:
            key.reset(field)
    else:
        if not Path(VALUES["command"]).is_file():
            raise SystemExit("GNOME Console is missing")
        for path in paths:
            other = Gio.Settings.new_with_path(schema, path)
            if path != PATH and other.get_string("binding") == VALUES["binding"]:
                raise SystemExit(f"XF86Launch2 already assigned at {path}")
        key.delay()
        for field, value in VALUES.items():
            if not key.set_string(field, value):
                raise SystemExit(f"Cannot set {field}")
        key.apply()
        if PATH not in paths and not media.set_strv(LIST, paths + [PATH]):
            raise SystemExit("Cannot enable GNOME shortcut")
    Gio.Settings.sync()


if __name__ == "__main__":
    main()
