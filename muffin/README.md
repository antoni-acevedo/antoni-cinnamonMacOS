# Muffin opcional: gaps, cambio de escritorio al arrastrar y titlebar con color dominante

Esta carpeta contiene tres parches separados para que quien quiera esas
funciones pueda reconstruir Muffin. **No los ejecuta ni los instala
`install.sh` general**: Muffin es el compositor de Cinnamon y un binario
incompatible puede dejar la sesión sin escritorio.

Los parches (sobre Muffin 6.8.6, en ese orden; ver `patches/README.md`):

1. `0001` — gaps configurables por borde (`window-gap`, `window-gap-top/right/bottom/left`).
2. `0002` — cambio de escritorio al arrastrar una ventana contra el borde
   izquierdo/derecho del monitor (dwell de 400 ms; un cambio por contacto).
3. `0003` — titlebar con el color más común de la ventana, activable con
   `gsettings set org.cinnamon.muffin titlebar-window-color true`. Ningún valor
   se fija solo: los gaps y la clave del titlebar se configuran aparte.

## Versión objetivo

- Fuente: [`linuxmint/muffin`](https://github.com/linuxmint/muffin), tag
  **6.8.6**, commit exacto `aae4394eb25407f7de1c9b7dff77b3969c01ada9`.
- Configuración donde se investigó originalmente: Cinnamon **6.8.4** y Muffin
  **6.8.6** en CachyOS.
- La pareja de referencia es **Cinnamon 6.8.4 + Muffin 6.8.6** (la configuración
  del anfitrión donde se preparó el cambio). El parche es para Muffin 6.8.6; no
  actualiza Cinnamon.
- Mint 22.3 trae Cinnamon/Muffin 6.6.2 y no es compatible con este instalador.
  Tampoco se admiten otras versiones de Cinnamon/Muffin ni futuras sin adaptar
  y probar el parche.
- El parche aplica y compila en una construcción X11, pero aún no se ha validado
  visualmente en ejecución. La combinación de versiones indicada es objetivo,
  no garantía de funcionamiento.

## Qué cambia cada parche

`patches/0001-window-gaps-muffin-6.8.6.patch` modifica tres partes de Muffin:

- `data/org.cinnamon.muffin.gschema.xml.in`: declara cinco claves enteras en
  `org.cinnamon.muffin`: `window-gap` (gap base), más
  `window-gap-top`, `window-gap-right`, `window-gap-bottom` y `window-gap-left`.
- `src/core/constraints.c`: reduce y desplaza el rectángulo objetivo al
  maximizar una ventana que no esté en estado `META_WINDOW_TILED_MAXIMIZED`.
- `src/core/window.c`: ajusta el área de colocación devuelta para ventanas
  acopladas/mosaico (`meta_window_get_tile_area`).

`patches/0002-edge-workspace-flip-muffin-6.8.6.patch` añade el cambio de
escritorio al arrastrar: con el puntero pegado al borde izquierdo/derecho del
monitor durante 400 ms, Muffin activa el escritorio vecino y lleva consigo la
ventana arrastrada. Un cambio por contacto con el borde (hay que alejarse del
borde para volver a activarlo); cancela el preview de tiling al cambiar.

`patches/0003-titlebar-dominant-color-muffin-6.8.6.patch` añade la clave
booleana `titlebar-window-color` al esquema. Activada, el compositor muestrea
cada 600 ms un recorte central de cada ventana visible, calcula su color más
común (histograma de 4 bits por canal) y el titlebar usa ese color en lugar del
fondo del tema; los bordes y el texto del titlebar siguen viniendo del tema.
Con la clave en `false` el titlebar es exactamente el del tema.

```bash
gsettings set org.cinnamon.muffin titlebar-window-color true
```

Las medidas son píxeles lógicos del rectángulo de ventana. Cada lado se puede
configurar independientemente. El valor `-1` en un lado significa heredar el
gap base; las dimensiones resultantes se limitan a un mínimo de 1 px. El parche
no cambia el dibujo de bordes/sombras, no añade controles a la interfaz gráfica
de Cinnamon y no configura automáticamente un perfil de gaps.

**Importante: los valores predeterminados sí crean un gap inferior de 8 px.**
`window-gap` tiene valor inicial `0`, los otros tres lados heredan ese valor,
pero `window-gap-bottom` empieza en `-1` y Muffin lo interpreta como gap base
`+ 8`. Por tanto, para quitar todos los gaps hay que establecer también el
inferior a `0`. Para obtener 80 px uniformes, configura el gap base a `80` y el
inferior explícitamente a `80`; si queda en `-1`, abajo será `88`.

Ejemplos (no los ejecuta el instalador):

```bash
gsettings set org.cinnamon.muffin window-gap 80
gsettings set org.cinnamon.muffin window-gap-bottom 80
# Desactivar todos los gaps, incluido el margen inferior predeterminado:
gsettings set org.cinnamon.muffin window-gap 0
gsettings set org.cinnamon.muffin window-gap-bottom 0
```

La clave base admite enteros desde `0`; las claves por lado admiten `-1` o más.
No uses valores extremos: aunque el tamaño calculado se limita a 1 px, el parche
no limita cuánto desplaza el origen de la ventana.

## Instalar en Arch Linux/CachyOS

> **Incidente conocido en CachyOS (10 dic 2026):** después de alinear Cinnamon y
> Muffin con paquetes oficiales archivados de Arch e instalar el Muffin parcheado
> 6.8.6-2, el usuario reportó que tras reiniciar las ventanas no se mostraban
> normalmente. La causa sigue sin diagnosticar. **No ejecutes esta ruta en un
> anfitrión CachyOS ni asumas que es compatible** hasta reproducir y validar la
> sesión gráfica en una VM CachyOS desechable. Ver `../TESTING.md` para la
> cronología, evidencia, rollback y pruebas pendientes. Además, compilar con
> `-Dintrospection=false` quitó `Clutter-0.typelib`, requerido por Cinnamon al
> iniciar: ese fallo dejó sin sesión gráfica al anfitrión. La opción ya está
> eliminada del instalador y el paquete ahora se genera con introspección
> activada; el resultado sigue sin estar validado visualmente en
> una sesión Cinnamon real. El aviso documenta el riesgo, no sustituye esa prueba.

`./muffin/install.sh` es un instalador independiente y **no lo ejecuta el
instalador general**. Comprueba las versiones y solo construye el parche para
Cinnamon 6.8.4 y Muffin 6.8.6. El código actual permite alinear paquetes de
Arch Linux y CachyOS con paquetes oficiales firmados del Arch Linux Archive,
tras la confirmación `ALIGN`; sin embargo, esa ruta falló gráficamente en un
anfitrión CachyOS y **no debe usarse allí** hasta completar el diagnóstico y
validarla en una VM CachyOS. En Arch también se requiere snapshot y TTY. El
instalador guarda Muffin para rollback, pero para restaurar Cinnamon y el sistema
completo hay que restaurar el snapshot. Las actualizaciones de la distribución
pueden reemplazar el paquete parcheado.

```bash
./muffin/install.sh --dry-run
./muffin/install.sh
```

El instalador solo soporta Arch Linux/CachyOS x86_64; no admite
Mint/Ubuntu/Debian. No lo ejecutes en el anfitrión; la primera instalación
corresponde a una VM desechable.

## Preparar una copia de fuente manualmente

Desde esta carpeta del proyecto:

```bash
git clone --depth 1 --branch 6.8.6 https://github.com/linuxmint/muffin.git muffin-src
git -C muffin-src rev-parse HEAD
git -C muffin-src apply --check ../muffin/patches/0001-window-gaps-muffin-6.8.6.patch
git -C muffin-src apply ../muffin/patches/0001-window-gaps-muffin-6.8.6.patch
```

El `rev-parse` debe mostrar exactamente el commit indicado arriba. Revisa el
parche antes de compilar. Sigue las instrucciones de construcción y empaquetado
de tu distribución y crea un paquete reversible; evita copiar archivos
manualmente sobre `/usr` o reemplazar Muffin sin guardar el paquete original.

## Pruebas/reversión obligatorias

Antes de usarlo en un sistema real, instalar solo dentro de una VM desechable
con Cinnamon 6.8.4 y Muffin 6.8.6. Verificar compilación, inicio de sesión,
gaps en ventanas maximizadas y acopladas, varios monitores, suspensión/reinicio
y actualización del sistema. Mantén un TTY o snapshot para restaurar Muffin.

Para revertir, usa la ruta del paquete original que imprime el instalador:
`sudo pacman -U -- /ruta/al/muffin-original.pkg.tar.zst`. No ejecutes `ninja
install` directamente en un sistema de uso diario.
