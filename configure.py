#!/usr/bin/env python3
"""Apply the recorded Cinnamon host profile."""
import re
import shutil
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote


def run(*args, check=True):
    return subprocess.run(args, check=check, text=True, capture_output=True)


def schema_exists(schema):
    regular = run("gsettings", "list-schemas")
    if schema in regular.stdout.splitlines():
        return True
    relocatable = run("gsettings", "list-relocatable-schemas")
    return schema in relocatable.stdout.splitlines()


def key_exists(schema, key, path=None):
    if not schema_exists(schema):
        return False
    schema_arg = schema + (":" + path if path else "")
    return key in run("gsettings", "list-keys", schema_arg).stdout.splitlines()


def set_value(schema, key, value, path=None):
    if not key_exists(schema, key, path):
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


def set_host_panel():
    schema, key = "org.cinnamon", "enabled-applets"
    if not key_exists(schema, key):
        return
    # Match the measured host panel exactly, removing target defaults such as
    # window-list and panel launchers. The installer's dconf backup is rollback.
    entries = [
        "panel1:left:0:menu@cinnamon.org:0",
        "panel1:right:0:systray@cinnamon.org:3",
        "panel1:right:1:xapp-status@cinnamon.org:4",
        "panel1:right:2:notifications@cinnamon.org:5",
        "panel1:right:3:printers@cinnamon.org:6",
        "panel1:right:4:removable-drives@cinnamon.org:7",
        "panel1:right:5:keyboard@cinnamon.org:8",
        "panel1:right:6:favorites@cinnamon.org:9",
        "panel1:right:7:network@cinnamon.org:10",
        "panel1:right:8:sound@cinnamon.org:11",
        "panel1:right:9:power@cinnamon.org:12",
        "panel1:right:11:calendar@cinnamon.org:13",
        "panel1:left:1:maximus-title@hanspr:15",
    ]
    set_strv(schema, key, entries)
    if key_exists(schema, "panel-launchers"):
        set_strv(schema, "panel-launchers", ["DEPRECATED"])
    if key_exists("org.x.apps.favorites", "list"):
        set_strv("org.x.apps.favorites", "list", [])
    return 15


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


def set_nemo_desktop_arrangement():
    """Match the host's manual desktop icon layout without touching positions."""
    path = Path.home() / ".config/nemo/desktop-metadata"
    lines = path.read_text().splitlines() if path.exists() else []
    section = "[desktop-monitor-0]"
    try:
        start = lines.index(section)
    except ValueError:
        lines.extend([section])
        start = len(lines) - 1

    end = next((i for i in range(start + 1, len(lines))
                if lines[i].startswith("[")), len(lines))
    desired = {
        "nemo-icon-view-keep-aligned": "true",
        "nemo-icon-view-auto-layout": "false",
    }
    for key, value in desired.items():
        prefix = key + "="
        existing = next((i for i in range(start + 1, end)
                         if lines[i].startswith(prefix)), None)
        if existing is None:
            lines.insert(end, prefix + value)
            end += 1
        else:
            lines[existing] = prefix + value
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n")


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
    set_value("org.cinnamon", "desktop-layout", "''")

    nemo_desktop = "org.nemo.desktop"
    for key, value in (("desktop-layout", "'true::false'"),
                       ("show-desktop-icons", "true"),
                       ("show-orphaned-desktop-icons", "true"),
                       ("use-desktop-grid", "true"),
                       ("horizontal-grid-adjust", "1.0"),
                       ("vertical-grid-adjust", "1.0"),
                       ("home-icon-visible", "false"),
                       ("computer-icon-visible", "false"),
                       ("trash-icon-visible", "false"),
                       ("network-icon-visible", "false"),
                       ("volumes-visible", "false")):
        set_value(nemo_desktop, key, value)
    set_nemo_desktop_arrangement()

    title_instance = set_host_panel()
    install_spice_setting("maximus-title@hanspr", "15.json", f"{title_instance}.json")
    install_spice_setting("RoundedCorners@klangman", "RoundedCorners@klangman.json",
                          "RoundedCorners@klangman.json")
    install_spice_setting("menu@cinnamon.org", "0.json", "0.json")
    extensions_schema, extensions_key = "org.cinnamon", "enabled-extensions"
    if key_exists(extensions_schema, extensions_key):
        # Match the host profile so target-only extensions cannot restyle the
        # panel or desklets after the theme settings have been applied.
        set_strv(extensions_schema, extensions_key, ["RoundedCorners@klangman"])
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
                            ("hide-mode", "'intelligent'"), ("theme", "'Big Sur Dark'"),
                           ("zoom-enabled", "false"), ("show-dock-item", "false"),
                           ("auto-pinning", "true"), ("current-workspace-only", "false"),
                           ("pinned-only", "false"), ("pressure-reveal", "false"),
                           ("tooltips-enabled", "true"), ("offset", "0"),
                           ("hide-delay", "0"), ("unhide-delay", "0"),
                           ("zoom-percent", "150"), ("monitor", "''"),
                           ("lock-items", "false")):
            set_value(plank, key, value, plank_path)

    print("Perfil Cinnamon del anfitrión aplicado.")


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] != "apply":
        raise SystemExit("Uso: configure.py apply")
    apply()
