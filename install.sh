#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PAYLOAD="$ROOT/payload"
STATE="$HOME/.local/state/cinnamon-macos"
BACKUP="$STATE/backups/first-install"
MODE="${1:-install}"
DRY_RUN=0

usage() {
  cat <<'EOF'
Uso: ./install.sh [install|update|--dry-run|--help]

install  Aplica la configuración (por defecto).
update   Busca cambios Git (si hay un remoto) y aplica la versión actual.
--dry-run  Valida estructura y muestra el destino sin cambiar el escritorio.
EOF
}

log() { printf '[cinnamon-macos] %s\n' "$*"; }
die() { printf '[cinnamon-macos] ERROR: %s\n' "$*" >&2; exit 1; }

case "$MODE" in
  --help|-h) usage; exit 0 ;;
  --dry-run) DRY_RUN=1 ;;
  install|update) ;;
  *) usage >&2; exit 2 ;;
esac

if [[ "$MODE" == update ]] && git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git -C "$ROOT" remote | grep -q .; then
    log "Buscando cambios de la rama configurada."
    git -C "$ROOT" pull --ff-only
  else
    log "Este checkout aún no tiene remoto Git; se aplicará el código local disponible."
  fi
fi

[[ -d "$PAYLOAD/cinnamon/desklets/macOSDashboard@local" ]] || die "No se encuentra el payload del desklet."
[[ -d "$PAYLOAD/cinnamon/applets/maximus-title@hanspr" ]] || die "No se encuentra el payload del applet."
command -v gsettings >/dev/null || die "gsettings no está instalado. Ejecuta esto en una sesión Cinnamon."
command -v python3 >/dev/null || die "Se necesita Python 3."

if (( DRY_RUN )); then
  log "Validación correcta. Destino: $HOME; no se cambió ninguna configuración."
  exit 0
fi

if [[ "${XDG_CURRENT_DESKTOP:-}" != *Cinnamon* ]] && [[ -z "${CINNAMON_MACOS_ALLOW_NON_CINNAMON:-}" ]]; then
  die "No parece una sesión Cinnamon. Inicia sesión en Cinnamon; para pruebas automatizadas usa CINNAMON_MACOS_ALLOW_NON_CINNAMON=1."
fi

mkdir -p "$BACKUP"
if command -v dconf >/dev/null; then
  for entry in \
    'org-cinnamon:/org/cinnamon/' \
    'org-cinnamon-theme:/org/cinnamon/theme/' \
    'org-cinnamon-interface:/org/cinnamon/desktop/interface/' \
    'org-gnome-interface:/org/gnome/desktop/interface/' \
    'xapp-favorites:/org/x/apps/favorites/' \
    'plank:/net/launchpad/plank/'; do
    name="${entry%%:*}"
    path="${entry#*:}"
    [[ -e "$BACKUP/dconf-$name.ini" ]] || dconf dump "$path" > "$BACKUP/dconf-$name.ini"
  done
fi
backup_once() {
  local src="$1" rel="$2" dst
  dst="$BACKUP/$rel"
  [[ -e "$src" || -L "$src" ]] || return 0
  [[ -e "$dst" || -L "$dst" ]] && return 0
  mkdir -p "$(dirname "$dst")"
  cp -a "$src" "$dst"
  log "Copia de seguridad: $src -> $dst"
}

backup_once "$HOME/.config/nemo/desktop-metadata" "nemo/desktop-metadata"

copy_tree() {
  local src="$1" dst="$2" rel="$3"
  backup_once "$dst" "$rel"
  mkdir -p "$dst"
  cp -a "$src"/. "$dst"/
}

copy_tree "$PAYLOAD/cinnamon/desklets/macOSDashboard@local" \
  "$HOME/.local/share/cinnamon/desklets/macOSDashboard@local" "desklets/macOSDashboard@local"
copy_tree "$PAYLOAD/cinnamon/applets/maximus-title@hanspr" \
  "$HOME/.local/share/cinnamon/applets/maximus-title@hanspr" "applets/maximus-title@hanspr"
copy_tree "$PAYLOAD/cinnamon/extensions/RoundedCorners@klangman" \
  "$HOME/.local/share/cinnamon/extensions/RoundedCorners@klangman" "extensions/RoundedCorners@klangman"
copy_tree "$PAYLOAD/cinnamon/icons" "$HOME/.local/share/cinnamon/icons" "cinnamon/icons"
copy_tree "$PAYLOAD/themes/MacMenu" "$HOME/.themes/MacMenu" "themes/MacMenu"
copy_tree "$PAYLOAD/icons/Bibata-Material-Classic" \
  "$HOME/.local/share/icons/Bibata-Material-Classic" "icons/Bibata-Material-Classic"
copy_tree "$PAYLOAD/icons/Bibata-Modern-Classic" \
  "$HOME/.icons/Bibata-Modern-Classic" "icons/Bibata-Modern-Classic"
copy_tree "$PAYLOAD/gtk-4.0" "$HOME/.config/gtk-4.0" "gtk-4.0"
copy_tree "$PAYLOAD/ulauncher/user-themes/liquid-glass-dark" \
  "$HOME/.config/ulauncher/user-themes/liquid-glass-dark" "ulauncher/liquid-glass-dark"
backup_once "$HOME/.config/ulauncher/settings.json" "ulauncher/settings.json"
mkdir -p "$HOME/.config/ulauncher"
cp -a "$PAYLOAD/ulauncher/settings.json" "$HOME/.config/ulauncher/settings.json"

install_dependencies() {
  local manager=""
  if command -v apt-get >/dev/null; then manager=apt
  elif command -v pacman >/dev/null; then manager=pacman
  elif command -v dnf >/dev/null; then manager=dnf
  else die "No se reconoce un gestor de paquetes compatible (apt, pacman o dnf)."; fi
  case "$manager" in
    apt)
      sudo apt-get update || log "Aviso: algunos repositorios APT no actualizaron; se intentará instalar con los índices disponibles."
      sudo apt-get install -y git curl plank nautilus xdg-utils
      ;;
    pacman) sudo pacman -S --needed --noconfirm git curl plank nautilus xdg-utils ;;
    dnf) sudo dnf install -y git curl plank nautilus xdg-utils ;;
  esac
}

if ! command -v git >/dev/null || ! command -v curl >/dev/null || ! command -v plank >/dev/null || \
   ! command -v nautilus >/dev/null || ! command -v xdg-mime >/dev/null; then
  log "Instalando dependencias (se solicitará autorización administrativa)."
  install_dependencies
fi

install_whitesur_icons() {
  local tmp icons_rev
  icons_rev="73d8040da51a9ed74e47c7366e7e9ff437601a5c"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  log "Descargando WhiteSur Icons desde el repositorio oficial (revisión fijada)."
  git clone --quiet --depth 1 https://github.com/vinceliuice/WhiteSur-icon-theme.git "$tmp/icons"
  git -C "$tmp/icons" fetch --quiet --depth 1 origin "$icons_rev"
  git -C "$tmp/icons" checkout --quiet "$icons_rev"

  backup_once "$HOME/.local/share/icons/WhiteSur" "icons/WhiteSur"
  backup_once "$HOME/.local/share/icons/WhiteSur-light" "icons/WhiteSur-light"
  backup_once "$HOME/.local/share/icons/WhiteSur-dark" "icons/WhiteSur-dark"
  bash "$tmp/icons/install.sh" --dest "$HOME/.local/share/icons"
  cp -a "$PAYLOAD/licenses/WhiteSur-icon-theme-COPYING" \
    "$HOME/.local/share/icons/WhiteSur-dark/COPYING"
  rm -rf "$tmp"
  trap - RETURN
}

install_whitesur_icons

backup_once "$HOME/.local/share/plank/themes/Big Sur Dark" "plank/Big Sur Dark"
mkdir -p "$HOME/.local/share/plank/themes/Big Sur Dark"
cp -a "$PAYLOAD/plank/themes/Big Sur Dark"/. "$HOME/.local/share/plank/themes/Big Sur Dark"/

if [[ -f "$PAYLOAD/wallpapers/macos-27-golden-4480x3088-26625.png" ]]; then
  mkdir -p "$HOME/.local/share/backgrounds/cinnamon-macos"
  backup_once "$HOME/.local/share/backgrounds/cinnamon-macos/macos-27-golden-4480x3088-26625.png" \
    "backgrounds/macos-27-golden-4480x3088-26625.png"
  cp -a "$PAYLOAD/wallpapers/macos-27-golden-4480x3088-26625.png" \
    "$HOME/.local/share/backgrounds/cinnamon-macos/"
fi

mkdir -p "$HOME/.config/autostart"
backup_once "$HOME/.config/autostart/plank.desktop" "autostart/plank.desktop"
cp -a "$PAYLOAD/autostart/plank.desktop" "$HOME/.config/autostart/plank.desktop"
if command -v ulauncher >/dev/null && [[ -f "$PAYLOAD/ulauncher/ulauncher.desktop" ]]; then
  backup_once "$HOME/.config/autostart/ulauncher.desktop" "autostart/ulauncher.desktop"
  cp -a "$PAYLOAD/ulauncher/ulauncher.desktop" "$HOME/.config/autostart/ulauncher.desktop"
fi

if command -v xdg-mime >/dev/null; then
  mime_backup="$BACKUP/default-inode-directory.txt"
  if [[ ! -e "$mime_backup" ]]; then
    xdg-mime query default inode/directory > "$mime_backup" || true
  fi
  xdg-mime default org.gnome.Nautilus.desktop inode/directory
fi

python3 "$ROOT/configure.py" apply

if command -v rcin >/dev/null 2>&1; then
  log "Recargando Cinnamon con rcin para aplicar los cambios."
  rcin || log "AVISO: rcin terminó con error; Cinnamon puede necesitar recarga manual."
else
  log "AVISO: no se encontró rcin; se omite la recarga de Cinnamon."
fi

# Cinnamon refresh may leave an existing Plank process alive but its dock
# invisible/unresponsive. Restart it explicitly instead of treating pgrep as
# proof that the dock is visible.
if command -v plank >/dev/null 2>&1; then
  if pgrep -x plank >/dev/null 2>&1; then
    log "Reiniciando el proceso existente de Plank."
    pkill -x plank || true
    for _ in {1..20}; do
      pgrep -x plank >/dev/null 2>&1 || break
      sleep 0.2
    done
    if pgrep -x plank >/dev/null 2>&1; then
      log "Plank no cerró normalmente; finalizando el proceso anterior."
      pkill -KILL -x plank || true
      for _ in {1..10}; do
        pgrep -x plank >/dev/null 2>&1 || break
        sleep 0.2
      done
    fi
  else
    log "Iniciando Plank."
  fi

  # Set the theme after stopping the old process: it can otherwise save its
  # cached 'Default' value on exit and overwrite the profile's selection.
  plank_schema="net.launchpad.plank.dock.settings"
  plank_path="/net/launchpad/plank/dock1/settings/"
  if gsettings list-relocatable-schemas | grep -Fxq "$plank_schema"; then
    plank_schema_path="$plank_schema:$plank_path"
    gsettings set "$plank_schema_path" theme "'Big Sur Dark'"
    selected_theme="$(gsettings get "$plank_schema_path" theme)"
    if [[ "$selected_theme" != "'Big Sur Dark'" ]]; then
      die "Plank no confirmó el tema solicitado (valor leído: $selected_theme)."
    fi
    log "Tema de Plank confirmado: $selected_theme."
  else
    log "AVISO: no se encontró el esquema de preferencias de Plank."
  fi

  if ! pgrep -x plank >/dev/null 2>&1; then
    mkdir -p "$STATE"
    nohup plank >>"$STATE/plank.log" 2>&1 &
    sleep 2
  fi

  if pgrep -x plank >/dev/null 2>&1; then
    log "Plank está ejecutándose."
  else
    log "AVISO: Plank no arrancó; revisa $STATE/plank.log."
  fi
else
  log "AVISO: no se encontró el ejecutable plank."
fi

log "Instalación/actualización aplicada."
log "Las copias originales están en: $BACKUP"
