# Pruebas aisladas en VM Cinnamon

## Aislamiento obligatorio

No ejecutar `install.sh install` ni `install.sh update` en el escritorio
anfitrión. Ejecutar todas las pruebas de configuración dentro de una VM Cinnamon
con snapshot/disco desechable. El anfitrión solo se usa para ejecutar QEMU y
guardar el ISO/disco bajo `/tmp/opencode/cinnamon-macos-vm/`.

## Entorno objetivo

- Linux Mint Cinnamon 22.3 x86_64 (ISO oficial), 4 vCPU, 6 GiB RAM y
  aceleración KVM. El smoke test usa live ISO con `-snapshot`, sin disco
  persistente; cerrar QEMU descarta todos los cambios.
- Inicio: `vm/start-live.sh`; verificar SHA-256 del ISO oficial antes de arrancar.
- El proyecto se pasa a la VM en `project.vfat`, una imagen FAT de solo lectura;
  no se monta ningún directorio anfitrión compartido.
- No compartir carpetas del anfitrión con la VM.

## Matriz mínima

1. `./install.sh --dry-run`: valida payload y no modifica preferencias.
2. `./install.sh install`: instala dependencias y personalización; verificar
   tema MacMenu, GTK Adwaita-dark, iconos WhiteSur-dark, panel superior de 30 px
   con título, cuatro desklets, wallpaper, Nautilus, CSS y dock Plank.
3. Ejecutar `./install.sh update` dos veces: sin duplicar applets/desklets ni
   degradar preferencias ajenas del panel.
4. Confirmar gaps: valores compatibles son establecidos; claves ausentes se
   omiten con aviso, no deben abortar la configuración.
5. Verificar copias originales en `~/.local/state/cinnamon-macos/backups/`.
6. Recargar Cinnamon solo dentro de la VM; verificar la apariencia efectiva.
7. Restaurar snapshot limpio y repetir si hay cambios en el instalador.

## Estado

ISO oficial descargado y SHA-256 verificado. Linux Mint Cinnamon 22.3 arrancó
en QEMU/KVM con `-snapshot`; el payload se transfirió en imagen FAT de solo
lectura, sin carpeta compartida. En la VM:

- `--dry-run` pasó sin cambiar preferencias.
- `install` terminó con código cero. APT informó del repositorio `cdrom:` sin
  Release file; la actualización de índices fue tolerada y las dependencias se
  instalaron correctamente. WhiteSur creó `WhiteSur`, `WhiteSur-light` y
  `WhiteSur-dark` en el perfil del usuario.
- `update` se ejecutó dos veces; ambas terminaron correctamente. La segunda
  ejecución conservó cuatro entradas `macOSDashboard@local` (sin duplicados).
- Se verificaron las cuatro posiciones de desklets, la URI del wallpaper y los
  respaldos de archivos, dconf y asociación MIME.
- `cinnamon --replace` dentro de la VM refrescó el panel y permitió confirmar
  visualmente el título `Escritorio - Inicio`, el wallpaper y los widgets.
- Mint 22.3 no contiene las claves `org.cinnamon.muffin.window-gap*`; se
  omitieron con aviso. No se validó el comportamiento visual de gaps ni la
  activación del dock tras un inicio de sesión nuevo.

Alcance de la validación: smoke test satisfactorio en Mint 22.3 live. No prueba
instalaciones persistentes, todas las variantes de distro, login nuevo ni
compatibilidad de gaps personalizados.
