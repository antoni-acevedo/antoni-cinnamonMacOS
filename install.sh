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

install_ulauncher() {
  local manager="$1"
  if command -v ulauncher >/dev/null 2>&1; then
    return
  fi

  case "$manager" in
    apt)
      . /etc/os-release
      if [[ "${ID:-}" == ubuntu || "${ID:-}" == linuxmint ]]; then
        sudo apt-get install -y software-properties-common
        sudo add-apt-repository -y ppa:agornostal/ulauncher
        sudo apt-get update || log "Aviso: se continúa con los índices disponibles pese a un repositorio APT sin Release."
        sudo apt-get install -y ulauncher
      elif apt-cache show ulauncher >/dev/null 2>&1; then
        sudo apt-get install -y ulauncher
      else
        die "Ulauncher no está disponible en los repositorios Debian configurados; instala un paquete oficial y vuelve a ejecutar."
      fi
      ;;
    pacman)
      if pacman -Si ulauncher >/dev/null 2>&1; then
        sudo pacman -S --needed ulauncher
      elif command -v paru >/dev/null 2>&1; then
        paru -S --needed ulauncher
      elif command -v yay >/dev/null 2>&1; then
        yay -S --needed ulauncher
      else
        command -v makepkg >/dev/null 2>&1 || \
          die "No se encontró makepkg para compilar Ulauncher desde AUR."
        [[ "$EUID" -ne 0 ]] || die "No ejecutes makepkg como root; vuelve a iniciar el instalador como usuario normal."
        log "Instalando herramientas de compilación y Ulauncher desde AUR con makepkg."
        sudo pacman -S --needed base-devel
        local build_dir
        build_dir="$(mktemp -d)"
        trap 'rm -rf -- "$build_dir"' RETURN
        git clone https://aur.archlinux.org/ulauncher.git "$build_dir/ulauncher"
        if ! (cd "$build_dir/ulauncher" && makepkg -si --needed) \
          2>&1 | tee "$build_dir/makepkg.log"; then
          if grep -Eiq '404|invalid or corrupted package|firma.*no es válida|signature.*invalid|PGP signature' \
            "$build_dir/makepkg.log"; then
            if ! command -v cachyos-rate-mirrors >/dev/null 2>&1; then
              die "Falló la descarga/verificación de dependencias y no está cachyos-rate-mirrors. Actualiza los mirrors del sistema y vuelve a ejecutar."
            fi
            log "Error de mirror/firma detectado; renovando mirrors CachyOS y reintentando una vez."
            sudo cachyos-rate-mirrors
            sudo pacman -Syy
            if ! (cd "$build_dir/ulauncher" && makepkg -si --needed); then
              die "Ulauncher sigue sin instalarse tras renovar mirrors; revisa mirrors y keyring del sistema."
            fi
          else
            die "Falló la compilación/instalación de Ulauncher desde AUR; revisa el error anterior."
          fi
        fi
        trap - RETURN
      fi
      ;;
    dnf)
      sudo dnf install -y ulauncher
      ;;
  esac

  command -v ulauncher >/dev/null 2>&1 || die "Ulauncher no quedó instalado."
}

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
      install_ulauncher apt
      ;;
    pacman)
      sudo pacman -S --needed git curl plank nautilus xdg-utils
      install_ulauncher pacman
      ;;
    dnf)
      sudo dnf install -y git curl plank nautilus xdg-utils
      install_ulauncher dnf
      ;;
  esac
}

if ! command -v git >/dev/null || ! command -v curl >/dev/null || ! command -v plank >/dev/null || \
   ! command -v nautilus >/dev/null || ! command -v xdg-mime >/dev/null || \
   ! command -v ulauncher >/dev/null; then
  log "Instalando dependencias, incluido Ulauncher (se solicitará autorización administrativa)."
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

# Edge gaps require the version-pinned Muffin patch. Install it only on the
# exact supported Arch/CachyOS pair; never replace an unknown window manager.
muffin_keys="$(gsettings list-keys org.cinnamon.muffin 2>/dev/null || true)"
gaps_ready=1
for key in window-gap window-gap-top window-gap-right window-gap-bottom window-gap-left; do
  grep -Fxq "$key" <<<"$muffin_keys" || gaps_ready=0
done
if (( gaps_ready )); then
  log "Los gaps de Muffin están disponibles y quedaron configurados."
elif command -v pacman >/dev/null 2>&1; then
  cinnamon_version="$(pacman -Q cinnamon 2>/dev/null | awk '{print $2}' | cut -d- -f1 || true)"
  muffin_version="$(pacman -Q muffin 2>/dev/null | awk '{print $2}' | cut -d- -f1 || true)"
  if [[ "$cinnamon_version" == 6.8.4 && "$muffin_version" == 6.8.6 ]]; then
    log "Instalando el parche de gaps compatible para Muffin 6.8.6."
    "$ROOT/muffin/install.sh"
  else
    log "AVISO: los gaps requieren Cinnamon 6.8.4/Muffin 6.8.6; no se reemplazará una versión no compatible."
  fi
else
  log "AVISO: esta versión de Muffin no incluye gaps por borde; la VM/distribución no coincide con la pareja soportada."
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
  plank_path="/net/launchpad/plank/docks/dock1/"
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
    # The Plank process may initialize its in-memory theme to Default while
    # starting. Flip the live setting after startup so it reloads the theme.
    if [[ -n "${plank_schema_path:-}" ]]; then
      gsettings set "$plank_schema_path" theme "'Default'"
      gsettings set "$plank_schema_path" theme "'Big Sur Dark'"
      selected_theme="$(gsettings get "$plank_schema_path" theme)"
      [[ "$selected_theme" == "'Big Sur Dark'" ]] || \
        die "Plank no retuvo el tema tras iniciarse (valor leído: $selected_theme)."
    fi
    log "Plank está ejecutándose."
  else
    log "AVISO: Plank no arrancó; revisa $STATE/plank.log."
  fi
else
  log "AVISO: no se encontró el ejecutable plank."
fi

# Reload Ulauncher after replacing its settings so the theme and Alt+q hotkey
# are active in this session, not only after the next login.
if command -v ulauncher >/dev/null 2>&1; then
  if pgrep -x ulauncher >/dev/null 2>&1; then
    pkill -x ulauncher || true
    for _ in {1..20}; do
      pgrep -x ulauncher >/dev/null 2>&1 || break
      sleep 0.2
    done
  fi
  mkdir -p "$STATE"
  nohup env GDK_BACKEND=x11 ulauncher --hide-window >>"$STATE/ulauncher.log" 2>&1 &
  sleep 3
  if pgrep -x ulauncher >/dev/null 2>&1; then
    log "Ulauncher está activo con tema Liquid Glass Dark y atajo Alt+q."
  else
    log "AVISO: Ulauncher no quedó activo; revisa $STATE/ulauncher.log."
  fi
fi

log "Instalación/actualización aplicada."
log "Las copias originales están en: $BACKUP"
