#!/usr/bin/env python3
"""Apply Cinnamon settings while preserving unrelated applets."""
import re
import shutil
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote


def run(*args, check=True):
    return subprocess.run(args, check=check, text=True, capture_output=True)


def schema_exists(schema):
    result = run("gsettings", "list-schemas")
    return schema in result.stdout.splitlines()


def key_exists(schema, key):
    if not schema_exists(schema):
        return False
    return key in run("gsettings", "list-keys", schema).stdout.splitlines()


def set_value(schema, key, value, path=None):
    if not key_exists(schema, key):
        print(f"Aviso: no existe {schema}.{key}; se omite.")
        return
    schema_arg = schema + (":" + path if path else "")
    run("gsettings", "set", schema_arg, key, value)


def strv(schema, key):
    raw = run("gsettings", "get", schema, key).stdout.strip()
    return re.findall(r"'((?:[^'\\]|\\.)*)'", raw)


def set_strv(schema, key, values):
    # GVariant string escaping: quote/backslash are the only characters needed
    # in these Cinnamon applet and desklet IDs.
    value = "[" + ", ".join("'" + item.replace("\\", "\\\\").replace("'", "\\'") + "'" for item in values) + "]"
    set_value(schema, key, value)


def backup_managed_file(path, relative):
    path = Path(path)
    backup = Path.home() / ".local/state/cinnamon-macos/backups/first-install" / relative
    if not path.exists() or backup.exists():
        return
    backup.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(path, backup)


def install_spice_setting(uuid, source_name, dest_name):
    source = Path(__file__).parent / "payload/cinnamon/spices" / uuid / source_name
    destination = Path.home() / ".config/cinnamon/spices" / uuid / dest_name
    if not source.is_file():
        return
    backup_rel = f"spices/{uuid}/{dest_name}"
    backup = Path.home() / ".local/state/cinnamon-macos/backups/first-install" / backup_rel
    marker = Path.home() / ".local/state/cinnamon-macos/managed" / backup_rel
    if marker.exists():
        return
    if destination.exists():
        backup_managed_file(destination, backup_rel)
    destination.parent.mkdir(parents=True, exist_ok=True)
    marker.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
    if uuid == "menu@cinnamon.org":
        import json
        values = json.loads(destination.read_text())
        if "menu-icon" in values:
            values["menu-icon"]["value"] = str(
                Path.home() / ".local/share/cinnamon/icons/apple-mark.svg")
        destination.write_text(json.dumps(values, ensure_ascii=False, indent=4) + "\n")
    marker.write_text("managed\n")


def add_title_applet():
    schema, key = "org.cinnamon", "enabled-applets"
    if not key_exists(schema, key):
        return
    entries = strv(schema, key)
    existing = next((e for e in entries if "maximus-title@hanspr" in e), None)
    entries = [e for e in entries if "maximus-title@hanspr" not in e]
    if existing:
        entries.append(existing)
        set_strv(schema, key, entries)
        match = re.search(r":(\d+)$", existing)
        return int(match.group(1)) if match else 15
    used = set()
    for entry in entries:
        match = re.search(r":(\d+)$", entry)
        if match:
            used.add(int(match.group(1)))
    instance = next(n for n in range(1, 10000) if n not in used)
    entries.append(f"panel1:left:1:maximus-title@hanspr:{instance}")
    set_strv(schema, key, entries)
    return instance


def add_dashboard_desklets():
    schema, key = "org.cinnamon", "enabled-desklets"
    if not key_exists(schema, key):
        return
    entries = strv(schema, key)
    own = [entry for entry in entries if entry.startswith("macOSDashboard@local:")]
    others = [entry for entry in entries if not entry.startswith("macOSDashboard@local:")]
    if len(own) >= 4:
        # Keep user-adjusted positions on updates, pruning only accidental duplicates.
        set_strv(schema, key, others + own[:4])
        return
    occupied = set()
    for entry in others:
        match = re.match(r"[^:]+:(\d+):", entry)
        if match:
            occupied.add(int(match.group(1)))
    for entry in own:
        match = re.match(r"[^:]+:(\d+):", entry)
        if match:
            occupied.add(int(match.group(1)))
    positions = ((75, 125), (75, 325), (75, 850), (75, 525))
    desired = list(own)
    candidate = 1
    for x, y in positions[len(desired):]:
        while candidate in occupied:
            candidate += 1
        desired.append(f"macOSDashboard@local:{candidate}:{x}:{y}")
        occupied.add(candidate)
        candidate += 1
    set_strv(schema, key, others + desired)
    if key_exists(schema, "next-desklet-id"):
        current = int(run("gsettings", "get", schema, "next-desklet-id").stdout.strip())
        set_value(schema, "next-desklet-id", str(max(current, max(occupied, default=0) + 1)))


def apply():
    set_value("org.cinnamon.theme", "name", "'MacMenu'")
    set_value("org.cinnamon.desktop.interface", "gtk-theme", "'Adwaita-dark'")
    set_value("org.cinnamon.desktop.interface", "icon-theme", "'WhiteSur-dark'")
    set_value("org.gnome.desktop.interface", "gtk-theme", "'Adwaita-dark'")
    set_value("org.gnome.desktop.interface", "icon-theme", "'WhiteSur-dark'")
    set_value("org.cinnamon.desktop.interface", "cursor-theme", "'Adwaita'")
    set_value("org.gnome.desktop.interface", "cursor-theme", "'Bibata-Modern-Classic'")
    set_value("org.cinnamon.desktop.interface", "font-name", "'Adwaita Sans 11'")
    set_value("org.gnome.desktop.interface", "font-name", "'Noto Sans 10'")

    set_strv("org.cinnamon", "panels-enabled", ["1:0:top"])
    set_strv("org.cinnamon", "panels-height", ["1:30"])
    set_strv("org.cinnamon", "panels-autohide", ["1:false"])
    set_value("org.cinnamon", "panel-zone-icon-sizes",
              "'[{\"panelId\": 1, \"left\": 0, \"center\": 0, \"right\": 24}]'")
    set_value("org.cinnamon", "panel-zone-symbolic-icon-sizes",
              "'[{\"panelId\": 1, \"left\": 19, \"center\": 28, \"right\": 16}]'")
    set_value("org.cinnamon.desktop.interface", "clock-show-date", "false")
    set_value("org.cinnamon.desktop.interface", "clock-show-seconds", "false")
    set_value("org.cinnamon.desktop.interface", "clock-use-24h", "true")

    title_instance = add_title_applet()
    install_spice_setting("maximus-title@hanspr", "15.json", f"{title_instance}.json")
    install_spice_setting("RoundedCorners@klangman", "RoundedCorners@klangman.json",
                          "RoundedCorners@klangman.json")
    install_spice_setting("menu@cinnamon.org", "0.json", "0.json")
    extensions_schema, extensions_key = "org.cinnamon", "enabled-extensions"
    if key_exists(extensions_schema, extensions_key):
        extensions = strv(extensions_schema, extensions_key)
        if "RoundedCorners@klangman" not in extensions:
            extensions.append("RoundedCorners@klangman")
            set_strv(extensions_schema, extensions_key, extensions)
    add_dashboard_desklets()

    muffin = "org.cinnamon.muffin"
    for key, value in (("window-gap", "10"), ("window-gap-top", "-1"),
                       ("window-gap-right", "-1"), ("window-gap-bottom", "10"),
                       ("window-gap-left", "-1")):
        set_value(muffin, key, value)

    bg = "org.cinnamon.desktop.background"
    wallpaper_path = Path.home() / ".local/share/backgrounds/cinnamon-macos/macos-27-golden-4480x3088-26625.png"
    wallpaper = "file://" + quote(str(wallpaper_path))
    set_value(bg, "picture-uri", "'" + wallpaper + "'")
    set_value(bg, "picture-options", "'zoom'")
    set_value(bg, "background-mode", "'mirror'")
    set_value(bg, "color-shading-type", "'solid'")
    set_value(bg, "picture-opacity", "100")
    set_value(bg, "primary-color", "'#000000'")
    set_value(bg, "secondary-color", "'#000000'")
    if key_exists(bg, "picture-uri-list"):
        entry = "[{'picture-uri': <'" + wallpaper + "'>, 'picture-options': <'zoom'>, " \
                "'color-shading-type': <'solid'>, 'primary-color': <'#000000'>, " \
                "'secondary-color': <'#000000'>}]"
        set_value(bg, "picture-uri-list", entry)

    plank = "net.launchpad.plank.dock.settings"
    if schema_exists(plank):
        plank_path = "/net/launchpad/plank/dock1/settings/"
        for key, value in (("position", "'bottom'"), ("icon-size", "48"),
                           ("alignment", "'center'"), ("items-alignment", "'center'"),
                           ("hide-mode", "'intelligent'"), ("theme", "'Default'"),
                           ("zoom-enabled", "false"), ("show-dock-item", "false"),
                           ("auto-pinning", "true"), ("current-workspace-only", "false"),
                           ("pinned-only", "false"), ("pressure-reveal", "false"),
                           ("tooltips-enabled", "true"), ("offset", "0"),
                           ("hide-delay", "0"), ("unhide-delay", "0"),
                           ("zoom-percent", "150"), ("monitor", "''"),
                           ("lock-items", "false")):
            set_value(plank, key, value, plank_path)

    print("Preferencias Cinnamon aplicadas; los applets no relacionados se conservaron.")


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] != "apply":
        raise SystemExit("Uso: configure.py apply")
    apply()
