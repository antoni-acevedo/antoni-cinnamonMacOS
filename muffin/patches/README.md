`0001-window-gaps-muffin-6.8.6.patch` añade cinco claves GSettings y ajusta el
rectángulo de maximización y el área de mosaico para dejar gaps por lado. El
gap inferior predeterminado es el gap base + 8 px. Aplica únicamente al tag
upstream 6.8.6; ver `../README.md` para las claves, ejemplos, compatibilidad,
estado de validación y precauciones de construcción/instalación.

El instalador `../install.sh` aplica, en orden alfabético, **todos** los
archivos `[0-9]*.patch` de esta carpeta y verifica el SHA-256 de cada uno en el
PKGBUILD. Actualmente aquí solo existe el parche de gaps: faltan por recuperar
los parches del cambio de escritorio al arrastrar una ventana y del titlebar
con el color dominante de la ventana (existían solo en la compilación local
del anfitrión; ver `../../TESTING.md`).
