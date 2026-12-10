#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PATCHES=(
  "$ROOT/patches/0001-window-gaps-muffin-6.8.6.patch"
  "$ROOT/patches/0002-edge-workspace-flip-muffin-6.8.6.patch"
  "$ROOT/patches/0003-titlebar-dominant-color-muffin-6.8.6.patch"
)
TARGET_CINNAMON="6.8.4"
TARGET_MUFFIN="6.8.6"

usage() {
  cat <<'EOF'
Uso: ./muffin/install.sh [--dry-run|--help]

Construye un paquete Muffin con gaps, cambio de escritorio al arrastrar al
borde y titlebar con color dominante, e instala el paquete mediante pacman.
Solo para Arch Linux/CachyOS con Cinnamon 6.8.4 y Muffin 6.8.6.
El instalador general ./install.sh no invoca este script.
EOF
}

die() { printf '[muffin-gaps] ERROR: %s\n' "$*" >&2; exit 1; }
warn() { printf '[muffin-gaps] AVISO: %s\n' "$*" >&2; }

case "${1:-}" in
  --help|-h) usage; exit 0 ;;
  --dry-run|"") ;;
  *) usage >&2; exit 2 ;;
esac

for patch_file in "${PATCHES[@]}"; do
  [[ -f "$patch_file" ]] || die "No se encuentra el parche: $patch_file"
done
[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 ]] || die "Se requiere Linux x86_64."
command -v pacman >/dev/null || die "Este instalador solo admite Arch Linux/CachyOS (pacman)."
command -v makepkg >/dev/null || die "Falta makepkg; instala el grupo base-devel."
command -v sudo >/dev/null || die "Falta sudo."
[[ "$EUID" -ne 0 ]] || die "No ejecutes este instalador como root; makepkg debe ejecutarse como usuario normal."

installed_version() {
  local package="$1" result
  result="$(pacman -Q "$package" 2>/dev/null)" || die "El paquete $package no está instalado."
  printf '%s\n' "${result##* }"
}

version_without_pkgrel() {
  local version="$1"
  version="${version%-*}"
  printf '%s\n' "${version%-*}"
}

CINNAMON_FULL="$(installed_version cinnamon)"
MUFFIN_FULL="$(installed_version muffin)"
CINNAMON_VERSION="$(version_without_pkgrel "$CINNAMON_FULL")"
MUFFIN_VERSION="$(version_without_pkgrel "$MUFFIN_FULL")"
CINNAMON_SYNC="$CINNAMON_FULL"
MUFFIN_SYNC="$MUFFIN_FULL"
NEED_ALIGNMENT=0
ALIGNMENT_SOURCE=repository
if [[ "$CINNAMON_VERSION" != "$TARGET_CINNAMON" || "$MUFFIN_VERSION" != "$TARGET_MUFFIN" ]]; then
  CINNAMON_SYNC="$(LC_ALL=C pacman -Si cinnamon 2>/dev/null | awk -F ':' '$1 ~ /Version/ { gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2; exit }')"
  MUFFIN_SYNC="$(LC_ALL=C pacman -Si muffin 2>/dev/null | awk -F ':' '$1 ~ /Version/ { gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2; exit }')"
  CINNAMON_SYNC_VERSION="$(version_without_pkgrel "$CINNAMON_SYNC")"
  MUFFIN_SYNC_VERSION="$(version_without_pkgrel "$MUFFIN_SYNC")"
  if [[ "$CINNAMON_SYNC_VERSION" != "$TARGET_CINNAMON" || "$MUFFIN_SYNC_VERSION" != "$TARGET_MUFFIN" ]]; then
    ALIGNMENT_SOURCE=archive
    CINNAMON_SYNC="6.8.4-1"
    MUFFIN_SYNC="6.8.6-1"
    DISTRO_ID="$(. /etc/os-release && printf '%s' "${ID:-}")"
    [[ "$DISTRO_ID" == arch || "$DISTRO_ID" == cachyos ]] || die "Los repositorios no ofrecen la pareja objetivo y la descarga archivada solo se admite en Arch Linux o CachyOS."
  fi
  NEED_ALIGNMENT=1
fi

printf '[muffin-gaps] Cinnamon detectado: %s\n' "$CINNAMON_FULL"
printf '[muffin-gaps] Muffin detectado:   %s\n' "$MUFFIN_FULL"
if [[ "${1:-}" == --dry-run ]]; then
  if (( ! NEED_ALIGNMENT )); then
    printf '[muffin-gaps] Pareja compatible ya instalada; dry-run: no se cambió el sistema.\n'
  elif [[ "$ALIGNMENT_SOURCE" == archive ]]; then
    printf '[muffin-gaps] Dry-run: se alinearía a Cinnamon %s y Muffin %s desde paquetes oficiales archivados; no se cambió el sistema.\n' "$CINNAMON_SYNC" "$MUFFIN_SYNC"
  else
    printf '[muffin-gaps] Dry-run: se alinearía a Cinnamon %s y Muffin %s; no se cambió el sistema.\n' "$CINNAMON_SYNC" "$MUFFIN_SYNC"
  fi
  exit 0
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/muffin-gaps.XXXXXXXX")"
trap 'rm -rf "$WORK"' EXIT
ROLLBACK_CACHE="$WORK/rollback-cache"
mkdir -p "$ROLLBACK_CACHE"

cat <<EOF

ADVERTENCIA: Muffin es el gestor de ventanas/compositor de Cinnamon.
Este paquete reemplazará el Muffin del sistema. Un fallo puede dejar la sesión
gráfica inutilizable. No continúes en tu escritorio de uso diario: prueba primero
en una VM desechable con snapshot y conserva acceso a una TTY.

Si las versiones instaladas no coinciden, primero se instalarán Cinnamon $CINNAMON_SYNC
y Muffin $MUFFIN_SYNC desde los repositorios configurados o, si ya avanzaron,
desde los paquetes oficiales archivados de Arch. En CachyOS esto mezcla
paquetes oficiales de Arch con el sistema CachyOS; verifica las firmas y
dependencias y haz snapshot antes de continuar. Esta operación actualiza el
entorno Cinnamon y puede dejar la sesión gráfica inutilizable. Las actualizaciones
de la distribución pueden sustituir el paquete personalizado. Solo se continuará
si la pareja instalada coincide exactamente con las versiones objetivo.
EOF
if (( NEED_ALIGNMENT )); then
  read -r -p "Para instalar la pareja compatible en este sistema escribe ALIGN: " answer
  [[ "$answer" == ALIGN ]] || die "Alineación cancelada por el usuario."
  if [[ "$ALIGNMENT_SOURCE" == repository ]]; then
    sudo pacman -S --needed "cinnamon=$CINNAMON_SYNC" "muffin=$MUFFIN_SYNC"
  else
    command -v curl >/dev/null || die "Se necesita curl para descargar los paquetes archivados."
    mkdir -p "$WORK/compatible-packages"
    CINNAMON_PACKAGE="$WORK/compatible-packages/cinnamon-$CINNAMON_SYNC-x86_64.pkg.tar.zst"
    MUFFIN_PACKAGE="$WORK/compatible-packages/muffin-$MUFFIN_SYNC-x86_64.pkg.tar.zst"
    curl -fL "https://archive.archlinux.org/packages/c/cinnamon/${CINNAMON_PACKAGE##*/}" -o "$CINNAMON_PACKAGE"
    curl -fL "https://archive.archlinux.org/packages/m/muffin/${MUFFIN_PACKAGE##*/}" -o "$MUFFIN_PACKAGE"
    curl -fL "https://archive.archlinux.org/packages/c/cinnamon/${CINNAMON_PACKAGE##*/}.sig" -o "$CINNAMON_PACKAGE.sig"
    curl -fL "https://archive.archlinux.org/packages/m/muffin/${MUFFIN_PACKAGE##*/}.sig" -o "$MUFFIN_PACKAGE.sig"
    pacman-key --verify "$CINNAMON_PACKAGE.sig" "$CINNAMON_PACKAGE" || die "Firma oficial inválida para Cinnamon."
    pacman-key --verify "$MUFFIN_PACKAGE.sig" "$MUFFIN_PACKAGE" || die "Firma oficial inválida para Muffin."
    [[ "$(pacman -Qp "$CINNAMON_PACKAGE" | awk '{print $1, $2}')" == "cinnamon $CINNAMON_SYNC" ]] || die "El paquete Cinnamon descargado no coincide con la versión requerida."
    [[ "$(pacman -Qp "$MUFFIN_PACKAGE" | awk '{print $1, $2}')" == "muffin $MUFFIN_SYNC" ]] || die "El paquete Muffin descargado no coincide con la versión requerida."
    sudo pacman -U -- "$CINNAMON_PACKAGE" "$MUFFIN_PACKAGE"
  fi
  CINNAMON_FULL="$(installed_version cinnamon)"
  MUFFIN_FULL="$(installed_version muffin)"
  CINNAMON_VERSION="$(version_without_pkgrel "$CINNAMON_FULL")"
  MUFFIN_VERSION="$(version_without_pkgrel "$MUFFIN_FULL")"
  [[ "$CINNAMON_VERSION" == "$TARGET_CINNAMON" && "$MUFFIN_VERSION" == "$TARGET_MUFFIN" ]] || die "Pacman no dejó instalada la pareja requerida."
fi

read -r -p "Para construir el Muffin parcheado escribe BUILD: " answer
[[ "$answer" == BUILD ]] || die "Cancelado por el usuario."

BACKUP_DIR="$HOME/.local/state/cinnamon-macos/muffin-backups"
# El rollback es siempre el paquete oficial sin parche (pkgrel 1 del archivo de
# Arch). Nuestras compilaciones parcheadas usan pkgrel >= 2, así que exigir esa
# versión evita guardar un paquete parcheado como si fuera el original, incluso
# cuando el Muffin instalado ya es una compilación propia.
ORIGINAL_VERSION="$TARGET_MUFFIN-1"
find_original_package() {
  local file version
  shopt -s nullglob
  for file in "$BACKUP_DIR"/muffin-*.pkg.tar.* /var/cache/pacman/pkg/muffin-*.pkg.tar.* "$ROLLBACK_CACHE"/muffin-*.pkg.tar.* "$WORK"/compatible-packages/muffin-*.pkg.tar.*; do
    [[ "$file" == *.sig ]] && continue
    version="$(pacman -Qp "$file" 2>/dev/null | awk '{print $2}')" || continue
    if [[ "$version" == "$ORIGINAL_VERSION" ]]; then
      printf '%s\n' "$file"
      return 0
    fi
  done
  return 1
}

if ! ORIGINAL_PACKAGE="$(find_original_package)"; then
  if [[ "$ALIGNMENT_SOURCE" == archive ]]; then
    ORIGINAL_PACKAGE="$WORK/compatible-packages/muffin-$ORIGINAL_VERSION-x86_64.pkg.tar.zst"
    [[ -f "$ORIGINAL_PACKAGE" ]] || die "No se encuentra el paquete Muffin archivado usado para alinear versiones."
  else
    printf '[muffin-gaps] No hay copia local del paquete original muffin %s; intentando descargarlo.\n' "$ORIGINAL_VERSION"
    if sudo pacman -Sw --cachedir "$ROLLBACK_CACHE" --noconfirm "muffin=$ORIGINAL_VERSION"; then
      ORIGINAL_PACKAGE="$(find_original_package)" || die "La descarga no produjo el paquete original exacto; no se instalará nada."
    elif [[ "$(. /etc/os-release && printf '%s' "${ID:-}")" == arch ]]; then
      ORIGINAL_PACKAGE="$WORK/rollback-cache/muffin-$ORIGINAL_VERSION-x86_64.pkg.tar.zst"
      curl -fL "https://archive.archlinux.org/packages/m/muffin/${ORIGINAL_PACKAGE##*/}" -o "$ORIGINAL_PACKAGE"
      curl -fL "https://archive.archlinux.org/packages/m/muffin/${ORIGINAL_PACKAGE##*/}.sig" -o "$ORIGINAL_PACKAGE.sig"
      pacman-key --verify "$ORIGINAL_PACKAGE.sig" "$ORIGINAL_PACKAGE" || die "Firma oficial inválida para el paquete Muffin de rollback."
    else
      die "No se pudo obtener el paquete original muffin $ORIGINAL_VERSION para rollback; coloca ese paquete verificado en $BACKUP_DIR."
    fi
  fi
fi

mkdir -p "$BACKUP_DIR"
ROLLBACK_PACKAGE="$BACKUP_DIR/$(basename "$ORIGINAL_PACKAGE")"
if [[ "$ORIGINAL_PACKAGE" != "$ROLLBACK_PACKAGE" ]]; then
  cp -n -- "$ORIGINAL_PACKAGE" "$ROLLBACK_PACKAGE"
fi
printf '[muffin-gaps] Paquete original guardado en: %s\n' "$ROLLBACK_PACKAGE"

PATCH_NAMES=()
PATCH_SHAS=()
PATCH_NAMES_FLAT=""
for patch_file in "${PATCHES[@]}"; do
  name="$(basename "$patch_file")"
  PATCH_NAMES+=("$name")
  PATCH_SHAS+=("$(sha256sum "$patch_file" | awk '{print $1}')")
  PATCH_NAMES_FLAT+=" $name"
  cp -- "$patch_file" "$WORK/$name"
done
PATCH_NAMES_FLAT="${PATCH_NAMES_FLAT# }"
PATCH_NAMES_LIST="$(printf "        '%s'\n" "${PATCH_NAMES[@]}")"
PATCH_SHAS_LIST="$(printf "        '%s'\n" "${PATCH_SHAS[@]}")"

cat > "$WORK/PKGBUILD" <<EOF
pkgname=muffin
pkgver=$TARGET_MUFFIN
pkgrel=5
pkgdesc='Cinnamon window manager based on Mutter, with window gaps, edge workspace flip and dominant-color titlebars'
arch=('x86_64')
url='https://github.com/linuxmint/muffin'
license=('GPL-2.0-or-later')
depends=('at-spi2-core' 'cairo' 'cinnamon-desktop' 'cinnamon-settings-daemon'
         'dconf' 'fontconfig' 'fribidi' 'gdk-pixbuf2' 'glib2' 'glibc'
         'graphene' 'gtk3' 'json-glib' 'libcanberra' 'libdrm' 'libglvnd'
         'libgudev' 'libice' 'libinput' 'libpipewire' 'libsm' 'libwacom'
         'libx11' 'libxau' 'libxcb' 'libxcomposite' 'libxcursor' 'libxdamage'
         'libxext' 'libxfixes' 'libxi' 'libxinerama' 'libxkbcommon'
         'libxkbcommon-x11' 'libxkbfile' 'libxrandr' 'libxtst' 'mesa' 'pango'
         'pipewire' 'python' 'startup-notification' 'systemd-libs' 'wayland'
         'xorg-xwayland')
if pacman -Qq xenity >/dev/null 2>&1; then
  depends+=('xenity')
else
  depends+=('zenity')
fi
makedepends=('git' 'gobject-introspection' 'gtk-doc' 'meson' 'ninja'
             'wayland-protocols' 'egl-wayland' 'glib2-devel')
source=('git+https://github.com/linuxmint/muffin.git#tag=$TARGET_MUFFIN'
$PATCH_NAMES_LIST)
sha256sums=('SKIP'
$PATCH_SHAS_LIST)

prepare() {
  cd "\$srcdir/muffin"
  [[ "\$(git rev-parse HEAD)" == 'aae4394eb25407f7de1c9b7dff77b3969c01ada9' ]] || {
    echo 'Unexpected upstream Muffin commit' >&2
    return 1
  }
  for patch in $PATCH_NAMES_FLAT; do
    git apply --check "\$srcdir/\$patch"
    git apply "\$srcdir/\$patch"
  done
}

build() {
  cd "\$srcdir/muffin"
  meson setup build --prefix=/usr --buildtype=plain \\
    -Dtests=false -Dinstalled_tests=false
  ninja -C build
}

package() {
  cd "\$srcdir/muffin"
  DESTDIR="\$pkgdir" meson install -C build
}
EOF

printf '[muffin-gaps] Construyendo Muffin %s desde el commit fijado; puede tardar varios minutos.\n' "$TARGET_MUFFIN"
(cd "$WORK" && makepkg --syncdeps --cleanbuild --noconfirm)
PACKAGE_FILE=""
while IFS= read -r candidate; do
  [[ "$(pacman -Qp "$candidate" 2>/dev/null | awk '{print $1}')" == muffin ]] || continue
  PACKAGE_FILE="$candidate"
  break
done < <(find "$WORK" -maxdepth 1 -type f -name 'muffin-*.pkg.tar.*' ! -name '*.sig' -print)
[[ -n "$PACKAGE_FILE" ]] || die "makepkg no produjo el paquete Muffin principal."
BUILT_DIR="$HOME/.local/state/cinnamon-macos/muffin-builds"
mkdir -p "$BUILT_DIR"
SAVED_PACKAGE="$BUILT_DIR/$(basename "$PACKAGE_FILE")"
cp -f -- "$PACKAGE_FILE" "$SAVED_PACKAGE"
PACKAGE_FILE="$SAVED_PACKAGE"
printf '[muffin-gaps] Paquete compilado guardado en: %s\n' "$PACKAGE_FILE"

printf '\nEl paquete ya está construido. Se instalará mediante pacman y reemplazará Muffin %s.\n' "$MUFFIN_FULL"
printf 'Rollback: sudo pacman -U -- %q\n' "$ROLLBACK_PACKAGE"
read -r -p "Para instalarlo escribe INSTALL: " answer
[[ "$answer" == INSTALL ]] || die "Paquete construido pero no instalado; se conserva el original."

sudo pacman -U -- "$PACKAGE_FILE"
printf '\n[muffin-gaps] Instalación terminada. Para volver atrás: sudo pacman -U -- %q\n' "$ROLLBACK_PACKAGE"
warn "Verifica Cinnamon en la VM y evita actualizar Cinnamon/Muffin sin revisar esta compatibilidad."
