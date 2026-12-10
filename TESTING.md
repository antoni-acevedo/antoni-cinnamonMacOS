# Pruebas aisladas en VM Cinnamon

## Aislamiento obligatorio

No ejecutar `install.sh install` ni `install.sh update` en el escritorio
anfitrión. Ejecutar todas las pruebas de configuración dentro de una VM Cinnamon
con snapshot/disco desechable. El anfitrión solo se usa para ejecutar QEMU y
guardar el ISO/disco bajo `/tmp/opencode/cinnamon-macos-vm/`.

## Entorno objetivo

- Linux Mint Cinnamon 22.3 x86_64 (ISO oficial), 4 vCPU, 4 GiB RAM y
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
   con título, cuatro desklets, wallpaper, Nautilus, CSS, tema Big Sur Dark de
   Plank, extensión Rounded Corners y Ulauncher con Liquid Glass Dark/Alt+q.
3. Ejecutar `./install.sh update` dos veces: verificar la composición exacta del
   panel del anfitrión, sin duplicar desklets ni cambiar sus posiciones guardadas.
4. Confirmar gaps: valores compatibles son establecidos; claves ausentes se
   omiten con aviso, no deben abortar la configuración.
5. Verificar copias originales en `~/.local/state/cinnamon-macos/backups/`.
6. Recargar Cinnamon solo dentro de la VM; verificar la apariencia efectiva.
7. Restaurar snapshot limpio y repetir si hay cambios en el instalador.
8. En Mint 22.3, verificar que avisa sobre gaps no soportados sin reemplazar
   Muffin; en Arch/CachyOS compatible, confirmar el flujo del instalador Muffin.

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
- Repetición focalizada en una sola VM de 4 GiB: `install.sh install` terminó
  con código cero; el instalador avisó que no sustituiría Muffin incompatible,
  y confirmó el tema de Plank como `Big Sur Dark`. Se abrió `plank --preferences`
  y el selector mostró realmente `Big Sur Dark` (no solo el valor de GSettings).
- En esa repetición quedó habilitada `RoundedCorners@klangman`; Ulauncher quedó
  activo y `Alt+q` abrió `Ulauncher - Application Launcher`. El perfil copió
  `Liquid Glass Dark`, `<Alt>q` y `start-at-login=true` a sus preferencias.
  No se probó un inicio de sesión posterior.
- Tras hacer transparentes `FillStartColor`, `FillEndColor` y
  `OuterStrokeColor` (alfa 0), poner `LineWidth=0` y ajustar `ItemPadding=3.6`,
  se repitió la instalación en una única VM de 4 GiB. `plank --preferences`
  siguió mostrando `Big Sur Dark`; el dock quedó integrado con el fondo, sin
  placa ni contorno, y con el espaciado horizontal del perfil.
- El parche aplica limpiamente al commit upstream Muffin 6.8.6
  (`aae4394eb25407f7de1c9b7dff77b3969c01ada9`), y su XML pasa parseo. Una
  compilación X11 terminó en `/tmp` en el anfitrión; no se instaló ni ejecutó.
- Se intentó compilar dentro de esta VM Mint 22.3, que trae Cinnamon/Muffin
  6.6.2 (pareja incompatible con el objetivo 6.8.4/6.8.6). El intento no llegó
  a completarse: quedó activado el backend nativo al configurar la compilación.
  No se reemplazó Muffin del sistema ni se probó el comportamiento visual.
- La validación visual del instalador Muffin queda pendiente; resultado parcial
  detallado en la prueba Arch de abajo.

### Prueba del instalador Muffin en Arch (8 dic 2026)

- Arch Linux live en QEMU/KVM, `-snapshot`, proyecto transferido en FAT de solo
  lectura. Se alineó desde Cinnamon 6.8.5/Muffin 6.8.7 al par oficial archivado
  Cinnamon 6.8.4-1/Muffin 6.8.6-1; las firmas de ambos paquetes se verificaron.
- `muffin/install.sh` compiló y luego instaló Muffin parcheado 6.8.6-2. `pacman
  -Q` confirmó Cinnamon 6.8.4-1 y Muffin 6.8.6-2. Se confirmó que existe la
  clave `window-gap` y que acepta/retiene el valor 24.
- Durante la prueba se detectó y corrigió que el instalador podía seleccionar
  primero el paquete auxiliar `muffin-debug` en vez del paquete `muffin`.
- No se pudo completar la comprobación visual: Xorg arrancó en negro y `startx`
  como usuario de prueba fue rechazado por la política de consola del live ISO.
  Por tanto, compilación e instalación quedaron verificadas, pero no se afirma
  todavía que el espaciado se vea correctamente en ventanas reales.
- Tras el reporte visual del usuario, se cambió Plank a `Big Sur Dark`, se
  añadieron reglas finales transparentes para panel/desklets y se limita la
  lista de extensiones a la del anfitrión. Las aserciones de configuración pasan;
  estos overrides aún requieren confirmación visual en el escritorio destino.
- El instalador invoca `rcin` al final cuando está disponible y reinicia Plank,
  aun si detecta un proceso previo; se debe validar este refresco en Cinnamon.
- La preferencia del tema de Plank usa el esquema reubicable en
  `/net/launchpad/plank/docks/dock1/`; la última prueba confirmó el selector
  visual de `Big Sur Dark`.

### Incidente del instalador Muffin en CachyOS (10 dic 2026)

**Estado: regresión gráfica reportada en el anfitrión; no repetir la instalación
en CachyOS ni considerar la combinación funcional hasta diagnosticarla en una VM
CachyOS desechable.** La prueba anterior solo verificó compilación/instalación en
Arch live; no verificó una sesión Cinnamon gráfica. El éxito de pacman no es una
prueba de que Muffin funcione en el escritorio.

#### Reproducción y cronología

- En el anfitrión CachyOS el usuario observó inicialmente Cinnamon `6.8.5-1.1` y
  Muffin `6.8.7-1.1`. `./muffin/install.sh` abortaba con:
  `Los repositorios CachyOS no ofrecen la pareja objetivo; no se mezclarán paquetes Arch archivados.`
- El commit `44eacbb` quitó ese bloqueo para CachyOS y permitió instalar desde
  Arch Linux Archive Cinnamon `6.8.4-1` y Muffin `6.8.6-1` después de la
  confirmación `ALIGN`, verificando firmas. **Esto fue un cambio no validado en
  CachyOS y no debe tomarse como una solución segura.**
- El usuario confirmó `ALIGN`, luego `BUILD`; `makepkg` terminó y generó
  Muffin `6.8.6-2`. En un primer intento no se ingresó exactamente `INSTALL`,
  por lo que el script canceló antes de instalar. El paquete compilado estaba
  dentro de `WORK` y se borró al salir; el paquete original de rollback sí quedó
  guardado.
- El commit `e8246bc` añadió búsqueda del Muffin original en el directorio de
  backups y copia del paquete construido a `~/.local/state/cinnamon-macos/muffin-builds/`.
  Después el usuario confirmó `INSTALL`; pacman finalizó sus hooks sin errores.
- Después de reiniciar, el usuario informó que las ventanas no se veían
  normalmente / el escritorio gráfico falló. Los logs no se inspeccionaron en
  este checkout; otra sesión reportó después el diagnóstico del typelib abajo.
  No hay confirmación aquí de que el rollback se haya ejecutado correctamente.
- El instalador indicó este paquete de rollback en ese anfitrión:
  `$HOME/.local/state/cinnamon-macos/muffin-backups/muffin-6.8.6-1-x86_64.pkg.tar.zst`.
  La restauración sugerida es `sudo pacman -U -- <esa ruta>` y reiniciar. Para
  recuperar también Cinnamon y demás paquetes reemplazados, usar el snapshot
  completo previo; el script solo guarda explícitamente el paquete Muffin.

#### Evidencia, hipótesis y trabajo pendiente

- **Confirmado:** la ruta de fallback a paquetes Arch se ejecutó en un sistema
  CachyOS; se sustituyeron paquetes del entorno Cinnamon antes de compilar. El
  Muffin parcheado se instaló según pacman, pero el escritorio falló tras
  reiniciar.
- **No confirmado:** la causa exacta de todos los síntomas gráficos. No afirmar
  que el parche de gaps sea la causa única. Hay un diagnóstico adicional de otra
  sesión (ver abajo), pero su corrección aún no está probada en este checkout.
- **Hipótesis a discriminar:** incompatibilidad al mezclar paquetes oficiales
  Arch con bibliotecas/configuración de CachyOS; opciones de compilación que no
  coinciden con el PKGBUILD de CachyOS; incompatibilidad concreta del Muffin
  6.8.6 parcheado con el stack gráfico presente. La compilación usada configura
  Meson con `--prefix=/usr --buildtype=plain -Dtests=false
  -Dinstalled_tests=false -Dintrospection=false`; en la salida de Arch aparecían
  `Wayland=true` y `Native Backend=true`. No se compararon estas opciones con el
  paquete oficial CachyOS.
- **No probado visualmente:** abrir sesión Cinnamon, decoración y visibilidad de
  ventanas, gaps, varios monitores, suspensión/reanudación y reinicio usando el
  Muffin parcheado. El test Arch se hizo en live ISO sin escritorio Cinnamon
  gráfico; compilación e instalación no cubren estas pruebas.
- **Siguiente paso obligatorio para otra IA:** verificar que el anfitrión fue
  restaurado; inspeccionar `journalctl -b -1` y coredumps, comparar
  PKGBUILD/opciones Meson y dependencias de CachyOS;
  reproducir en una VM CachyOS con snapshot antes de cambiar código o recomendar otra instalación.
  Hasta entonces, deshabilitar o bloquear la ruta que instala paquetes Arch
  archivados en CachyOS. Mantener la confirmación `ALIGN` y el rollback/snapshot.

#### Diagnóstico posterior reportado por otra sesión (pendiente de integrar)

- El usuario compartió un reporte de otra sesión que atribuye el fallo de inicio
  de Cinnamon a `-Dintrospection=false` en `muffin/install.sh`: el paquete
  resultante carecía de `Clutter-0.typelib`, que Cinnamon importa desde
  JavaScript. Según ese reporte, el log confirmó la ausencia y restaurar el
  Muffin original devolvió el typelib. Esto explica el error de inicio descrito
  allí; no prueba por sí solo que explique todos los síntomas visuales.
- Esa sesión reportó haber quitado `-Dintrospection=false` y compilado como
  `6.8.6-3`; ese cambio no llegó a este repositorio, pero ya está integrado por
  otra vía: `muffin/install.sh` ya no pasa `-Dintrospection=false` y genera el
  paquete como `muffin 6.8.6-4` (introspección activada, opción por defecto de
  upstream). Sigue pendiente confirmar visualmente el inicio de sesión y el
  render con ese paquete en una VM CachyOS con snapshot.
- El usuario también recuerda un parche distinto para mover/cambiar el escritorio
  al arrastrar una ventana. No existe un segundo parche de ese tipo en este
  checkout: solo está `muffin/patches/0001-window-gaps-muffin-6.8.6.patch`.
  Solicitar/localizar el archivo o commit de ese cambio; no inventar su contenido.
- Tras instalar `6.8.6-4` el usuario confirmó que el flujo funciona, pero reportó
  que al Muffin reconstruido le faltan dos comportamientos de su compilación
  original: (1) cambiar de escritorio mientras se mantiene arrastrada una ventana
  y (2) titlebar que toma el color más abundante de la ventana. Esos parches
  nunca se subieron a este repositorio; recuperar los archivos `.patch` desde el
  PC donde se compiló la versión original o desde la otra sesión, guardarlos como
  `muffin/patches/0002-*.patch` y `0003-*.patch`, y verificar que aplican sobre
  el commit `aae4394`. El instalador (`2451cc9`+) ya genera el PKGBUILD con todos
  los parches numerados, sus SHA-256 y los aplica en orden en `prepare()`.
- En una ejecución posterior, el usuario llegó a `BUILD` y el script intentó
  obtener el rollback con la versión completa `muffin=6.8.6-3`; CachyOS respondió
  `no se ha encontrado el paquete`. **Corregido:** el rollback ahora es siempre el
  paquete oficial sin parche `muffin-$TARGET_MUFFIN-1` (`6.8.6-1`), buscado
  primero en los respaldos guardados y después en caché; un paquete parcheado
  (`pkgrel >= 2`) nunca se guarda como original. Verificado con simulación: con
  Muffin `6.8.6-3` instalado y respaldo `6.8.6-1` presente, el flujo
  `BUILD`/`INSTALL` completo termina e instala el paquete `6.8.6-4`; sin copia
  local aborta antes de construir con un mensaje que indica dónde colocar el
  paquete verificado.

Alcance de la validación: smoke test satisfactorio en Mint 22.3 live. No prueba
instalaciones persistentes, todas las variantes de distro, login nuevo ni
compatibilidad de gaps personalizados.
