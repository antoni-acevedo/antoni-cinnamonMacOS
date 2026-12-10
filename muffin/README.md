# Muffin opcional: gaps de ventanas

Esta carpeta contiene un parche separado para que quien necesite gaps mayores
de 64 px pueda reconstruir Muffin. **No lo ejecuta ni lo instala
`install.sh`**: Muffin es el compositor de Cinnamon y un binario incompatible
puede dejar la sesión sin escritorio.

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

El parche agrega `window-gap` y ajustes por borde `window-gap-top/right/bottom/left`
al esquema de GSettings; `-1` hereda el gap base y abajo usa base + 8 px. Los
gaps se aplican a ventanas maximizadas o acopladas. **No fija ningún valor**:
por ejemplo, 80 px deben configurarse aparte después de instalar.

## Instalar en Arch Linux/CachyOS

`./muffin/install.sh` es un instalador independiente y **no lo ejecuta el
instalador general**. Comprueba las versiones y solo construye el parche para
Cinnamon 6.8.4 y Muffin 6.8.6. Si la pareja instalada no coincide y los
repositorios ya avanzaron, en Arch Linux y CachyOS puede ofrecer alinearla con
paquetes oficiales firmados de esas versiones del Arch Linux Archive, tras la
confirmación explícita `ALIGN`. En CachyOS esto mezcla paquetes oficiales de
Arch con el sistema CachyOS; verifica que las firmas se acepten y que las
dependencias sean compatibles. Haz snapshot antes de continuar y conserva una
TTY: el instalador guarda el Muffin original para revertir el parche, pero para
restaurar Cinnamon y el sistema completo hay que restaurar el snapshot. Las
actualizaciones de la distribución pueden reemplazar el paquete parcheado.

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
