# cinnamonMacOs

Instalador de usuario para reproducir la personalización Cinnamon documentada
en `Configuracion_Cinnamon_actual.txt`. Está pensado para Cinnamon sobre Linux
Mint/Ubuntu/Debian, Arch/CachyOS o Fedora. No cambia paquetes del sistema salvo
las dependencias declaradas. El panel se fija deliberadamente a la composición
medida en este anfitrión; se quitan los applets que no pertenezcan a esa lista.

## Instalar

Desde un checkout del repositorio y dentro de la sesión Cinnamon:

```bash
./install.sh --dry-run
./install.sh install
```

El instalador guarda los archivos que vaya a reemplazar en
`~/.local/state/cinnamon-macos/backups/first-install`. Se necesita conexión a
Internet y `sudo` para dependencias y los iconos WhiteSur oficiales. No ejecutar con
`sudo`: la personalización se instala solo en el usuario actual.
La primera instalación guarda también exportaciones dconf y el MIME file-manager
anterior en `~/.local/state/cinnamon-macos/backups/first-install`.

## Actualizar

En el checkout usado para instalar:

```bash
./update.sh
```

`update.sh` hace `git pull --ff-only` si el checkout tiene un remoto configurado y
luego vuelve a aplicar el payload y la revisión fijada de WhiteSur Icons. Al
final intenta recargar Cinnamon mediante `rcin` (si está instalado) y reinicia
Plank para recuperar el dock incluso si quedó un proceso antiguo activo. Si no
arranca, guarda su salida en `~/.local/state/cinnamon-macos/plank.log`. También
se puede invocar el mismo flujo con `./install.sh update`. Si no
hay remoto (como en esta copia inicial), solo puede aplicar los archivos locales;
no hay servidor de actualizaciones hasta publicar el repositorio y configurar
su URL. El procedimiento es idempotente: fija el panel a la composición del
anfitrión y mantiene posiciones ya personalizadas de los desklets en
actualizaciones; la copia original inicial se conserva en el directorio de
backups.

## Alcance y seguridad

- El instalador general no compila ni reemplaza Cinnamon/Muffin. Si una
  distribución no tiene las claves de gaps, `configure.py` las omite. El parche
  opcional y el instalador separado para Muffin 6.8.6 están en [`muffin/`](muffin/);
  este último alinea Cinnamon 6.8.4/Muffin 6.8.6 si el repositorio lo ofrece y
  advierte antes de reemplazar los paquetes del escritorio.
- No instala Ulauncher ni corrige su error de lanzamiento; solo instala el tema
  Liquid Glass Dark y preferencias si ya se usa Ulauncher.
- El perfil pone Plank en autoinicio y selecciona el tema `Default`, que es el
  tema activo del dock en el anfitrión de referencia.
- Instala y habilita únicamente `RoundedCorners@klangman` con radio 17 px y sus
  preferencias del menú/app title; reemplaza extensiones del destino para evitar
  que alteren el aspecto del panel y los widgets. La configuración previa se
  guarda en el respaldo dconf.
- Configura el menú con el icono Apple incluido en el payload, el panel a 30 px,
  y conserva los tamaños de iconos y opciones de reloj que se midieron.
- Conserva Adwaita-dark como tema GTK e instala WhiteSur-dark como tema de
  iconos desde el repositorio oficial en una revisión fija.
- Instala Bibata Modern Classic como tema de cursor GTK; Cinnamon conserva el
  cursor Adwaita que ya estaba seleccionado.
- Selecciona Nautilus para `inode/directory`, instala Plank y lo habilita al
  iniciar sesión. Ulauncher se configura/auto-inicia solo si ya está instalado.
- No toca ni instala el escritorio anfitrión durante el desarrollo. Las
  pruebas de instalación deben ejecutarse en la VM Cinnamon descrita en
  `TESTING.md`.
- El wallpaper incluido es el que estaba activo en esta configuración; puede
  sustituirse/eliminarse antes de redistribuir el proyecto.

## Desinstalación manual

No hay todavía una desinstalación automática porque algunas preferencias
pueden haber sido cambiadas por el usuario después de instalar. Para restaurar
los archivos originales, copiar selectivamente desde
`~/.local/state/cinnamon-macos/backups/first-install`; para las preferencias,
restablecerlas desde Configuración de Cinnamon o restaurar un respaldo dconf.

Ver `THIRD_PARTY.md` para atribuciones y `TESTING.md` para el plan de VM.
