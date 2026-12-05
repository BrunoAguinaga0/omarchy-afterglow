# Omarchy Afterglow

*[Read in English](README.md)*

Un escritorio para [Omarchy](https://omarchy.org) que se tiñe y late con lo que estás escuchando. La portada del disco colorea la barra, el halo pulsa con los graves, el bloqueo se enmarca en un aura y el protector de pantalla es la portada. Alrededor, una barra en islas de vidrio, un menú, paneles y avisos redibujados, y todo sigue los colores de tu tema (en las capturas, Ristretto).

![Escritorio Omarchy Afterglow](docs/screenshots/desktop.webp)

Recorrido completo, parte por parte: **[brunoaguinaga0.github.io/omarchy-afterglow](https://brunoaguinaga0.github.io/omarchy-afterglow/)** (en español e inglés).

## Cómo se ve

### Barra en islas

Escritorios con una pastilla animada e íconos de las apps a la izquierda, el reloj o el reproductor en el centro, y el estado a la derecha.

![Barra](docs/screenshots/bar.webp)

### Reproductor en la barra

Al pasar el mouse se abre el menú con la portada y los controles. El halo, el borde y los botones toman los colores de la portada y laten con la música (`cava`). Con ventanas abiertas, un marco de luz con esos colores las rodea; en un escritorio vacío la pastilla crece y la luz corre por abajo y los costados de la pantalla.

<img src="docs/screenshots/music-crop.webp" width="460" alt="Menú del reproductor">

### Centro de control

Wi‑Fi, Bluetooth, no molestar, luz nocturna, micrófono, luces de música, volumen, brillo y batería. La › de cada botón abre su página dentro del mismo panel, y la batería de la barra lleva un rayo mientras carga.

<img src="docs/screenshots/control-crop.webp" width="420" alt="Centro de control">

### Páginas y paneles

Wi‑Fi, Bluetooth, Audio, Pantalla y Batería son páginas del centro de control (Super+Ctrl+N, B, A, D, P). Rendimiento y Clima son paneles de la barra. Todos llevan el vidrio de las islas, con lo encendido o elegido en el color de acento.

| Wi‑Fi | Audio | Rendimiento |
|---|---|---|
| ![Página de Wi‑Fi](docs/screenshots/panel-wifi.webp) | ![Página de audio](docs/screenshots/panel-audio.webp) | ![Panel de rendimiento](docs/screenshots/panel-performance.webp) |
| **Batería** | **Bluetooth · Pantalla** | **Clima** |
| ![Página de batería](docs/screenshots/panel-battery.webp) | ![Página de Bluetooth](docs/screenshots/panel-bluetooth.webp) ![Página de pantalla](docs/screenshots/panel-display.webp) | ![Panel del clima](docs/screenshots/panel-weather.webp) |

### Menú de Super + Espacio

Buscador con lupa, íconos en cuadraditos, separadores y ayuda de teclado. Todos los submenús de Omarchy salen con este diseño.

| Menú principal | Sistema |
|---|---|
| ![Menú](docs/screenshots/menu.webp) | ![Menú Sistema](docs/screenshots/menu-system.webp) |

### Avisos de volumen y brillo

<img src="docs/screenshots/osd-crop.webp" width="320" alt="Aviso de volumen">

### Pantalla de bloqueo y protector

El fondo entero toma los colores de la portada, la tarjeta de música queda en el centro y un aura alrededor de la pantalla late con la música (sin música, respira lenta en los colores del tema). El borde de la contraseña toma el color de la canción y se enciende al escribir. Los textos siguen el idioma de Omarchy. El protector muestra la portada grande con el aura, o un reloj si no suena nada.

| Bloqueo | Protector |
|---|---|
| ![Bloqueo](docs/screenshots/lock.webp) | ![Protector](docs/screenshots/screensaver.webp) |

### Ventanas y terminal

Vidrio esmerilado, esquinas de 18 px, ventana inactiva atenuada, borde solo con dos o más ventanas y animaciones suaves. Terminal `foot` con márgenes amplios, prompt `starship` en píldoras y `fastfetch` compacto con logo propio.

![Terminal](docs/screenshots/terminal.webp)

### También

- **Colores que siguen al tema:** al cambiar de tema, el hook `bruno-colors` recolorea el menú, las notificaciones, los paneles de la barra, el prompt y fastfetch.
- **Pantalla de arranque** Plymouth "bruno" (fondo desenfocado, tarjeta de vidrio, contraseña redondeada) y **cursor** Catppuccin Mocha Dark.

## Instalar

La forma más simple es pedirle a una IA con acceso a tu terminal (Claude Code, por ejemplo) que siga [`INSTRUCCIONES-IA.md`](INSTRUCCIONES-IA.md) (en inglés: [`INSTRUCTIONS-AI.md`](INSTRUCTIONS-AI.md)). La guía aplica solo lo visual: no toca tus monitores, atajos, dock ni tiempos de bloqueo, y guarda una copia `.bak` de todo lo que reemplaza. También se puede seguir a mano.

**Requisitos:** Omarchy 4.5 con Hyprland, `cava`, las fuentes Adwaita Mono y JetBrains Mono Nerd, y `sudo` para la pantalla de arranque y el cursor.

`bruno.bar`, `bruno.clock`, `bruno.menu`, `bruno.osd` y `bruno.workspaces` son copias modificadas de los plugins de Omarchy 4.5.0. Con una versión mucho más nueva, alguno puede no cargar.

## Qué hay en el repo

| Parte | Plugin o archivo | Origen |
|---|---|---|
| Barra en islas | `plugins/bruno.bar` | copia de `omarchy.bar` |
| Escritorios | `plugins/bruno.workspaces` | copia de `omarchy.workspaces` |
| Reloj que se corre con la música | `plugins/bruno.clock` | copia de `omarchy.clock` |
| Reproductor | `plugins/bruno.music` | propio |
| Centro de control | `plugins/bruno.control` | propio |
| Menú | `plugins/bruno.menu` | copia de `omarchy.menu` |
| Avisos de volumen y brillo | `plugins/bruno.osd` | copia de `omarchy.osd` |
| Bloqueo y protector | `plugins/bibek.lock` | [omarchy-better-lock](https://github.com/BibekBhusal0/omarchy-better-lock) de Bibek Bhusal (MIT), con cambios |
| Rendimiento en un ícono | `plugins/skyhonnor.performance` | [omarchy-performance](https://github.com/SkyHonnor/omarchy-performance) de SkyHonnor (MIT), opción `compact` |
| Orden de la barra y plugins activos | `config/omarchy/shell.json` | |
| Vidrio del menú, las notificaciones y los paneles de la barra | `config/omarchy/shell.toml` | |
| Opciones del bloqueo | `config/omarchy/lock.json` | |
| Espacios, animaciones, atenuado, bordes | `config/hypr/looknfeel.lua` | |
| Esquinas y cursor | final de `config/hypr/hyprland.lua` | |
| Terminal, prompt, fastfetch | `config/foot/foot.ini`, `config/starship.toml`, `config/fastfetch/` | |
| Colores que siguen al tema | `config/omarchy/hooks/theme-set.d/bruno-colors` | propio |
| Arranque y cursor | `config/omarchy/plymouth/` | propio |
| Vidrio, esquinas, protector de terminal apagado | `state/toggles/` | interruptores de Omarchy |

## Licencia

MIT, ver [`LICENSE`](LICENSE). Hay partes que vienen de Omarchy, omarchy-better-lock y omarchy-performance, también MIT; ver [`NOTICE.md`](NOTICE.md).

## Para mi propia compu

`sync.sh` y `restore.sh` son para mantener **mi** instalación completa, con mis preferencias personales incluidas. Si querés usar el diseño, seguí [`INSTRUCCIONES-IA.md`](INSTRUCCIONES-IA.md).

Guardar cambios:

```bash
./sync.sh
git status
git commit -am "..." && git push
```

Restaurar en otra compu mía:

```bash
gh repo clone BrunoAguinaga0/omarchy-afterglow
cd omarchy-afterglow
omarchy pkg add cava
./restore.sh
```

`restore.sh` copia los plugins y la config, deja los interruptores de Omarchy exactamente como en el repo, aplica el tema y el fondo (`state/theme`, `state/background`), enlaza el plugin de Superwhisper si la app está instalada y reinicia el shell. Todo lo que reemplaza queda antes en `*.bak.<fecha>`. El cursor y la pantalla de arranque se instalan aparte con `~/.config/omarchy/plymouth/install.sh` (pide sudo).
