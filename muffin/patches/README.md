- `0001-window-gaps-muffin-6.8.6.patch` añade gaps configurables por borde y el
  rango ampliado en el esquema, sobre el tag upstream 6.8.6.
- `0002-edge-workspace-flip-muffin-6.8.6.patch` cambia de escritorio mientras se
  arrastra una ventana contra el borde izquierdo/derecho del monitor (dwell de
  400 ms, un cambio por contacto con el borde).
- `0003-titlebar-dominant-color-muffin-6.8.6.patch` añade la clave
  `titlebar-window-color` al esquema; activada, el titlebar toma el color más
  común del contenido de la ventana (muestreo cada 600 ms en el compositor).

Los tres aplican únicamente sobre el tag upstream 6.8.6 (commit
`aae4394eb25407f7de1c9b7dff77b3969c01ada9`), en ese orden; ver `../README.md`
para compatibilidad, estado de validación y precauciones de construcción e
instalación.
