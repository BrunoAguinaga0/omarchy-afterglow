# Omarchy Afterglow

*[Leer en español](README.es.md)*

An [Omarchy](https://omarchy.org) desktop that takes on the color and the beat of whatever you're listening to. The album cover tints the bar, the glow pulses with the bass, the lock screen is framed in an aura and the screensaver is the cover itself. Around it: a bar of glass islands, a redrawn menu, panels and on-screen notices, all following your theme's colors (Ristretto in the screenshots).

![Omarchy Afterglow desktop](docs/screenshots/desktop.webp)

Full tour, part by part: **[brunoaguinaga0.github.io/omarchy-afterglow](https://brunoaguinaga0.github.io/omarchy-afterglow/)** (English and Spanish).

## What it looks like

The screenshots show Omarchy in Spanish; menus and labels follow your system language.

### Island bar

Workspaces with an animated pill and app icons on the left, the clock or the player in the middle, and status on the right.

![Bar](docs/screenshots/bar.webp)

### Player in the bar

Hovering opens a menu with the cover and controls. The glow, border and buttons take the cover's colors and pulse with the music (`cava`). With windows open, a frame of light in those colors surrounds them; on an empty desktop the pill grows and the light runs along the bottom and sides of the screen.

<img src="docs/screenshots/music-crop.webp" width="460" alt="Player menu">

### Control center

Wi‑Fi, Bluetooth, do not disturb, night light, microphone, music lights, volume, brightness and battery. The › on each button opens its page inside the same panel, and the battery in the bar gets a bolt while charging.

<img src="docs/screenshots/control-crop.webp" width="420" alt="Control center">

### Pages and panels

Wi‑Fi, Bluetooth, Audio, Display and Battery are pages of the control center (Super+Ctrl+N, B, A, D, P). Performance and Weather are bar panels. All share the islands' glass, with what is on or chosen in the accent color.

| Wi‑Fi | Audio | Performance |
|---|---|---|
| ![Wi‑Fi page](docs/screenshots/panel-wifi.webp) | ![Audio page](docs/screenshots/panel-audio.webp) | ![Performance panel](docs/screenshots/panel-performance.webp) |
| **Battery** | **Bluetooth · Display** | **Weather** |
| ![Battery page](docs/screenshots/panel-battery.webp) | ![Bluetooth page](docs/screenshots/panel-bluetooth.webp) ![Display page](docs/screenshots/panel-display.webp) | ![Weather panel](docs/screenshots/panel-weather.webp) |

### Super + Space menu

Search field with a magnifier, icons in small squares, separators and a keyboard hint. Every Omarchy submenu gets this design.

| Main menu | System |
|---|---|
| ![Menu](docs/screenshots/menu.webp) | ![System menu](docs/screenshots/menu-system.webp) |

### Volume and brightness notices

<img src="docs/screenshots/osd-crop.webp" width="320" alt="Volume notice">

### Lock screen and screensaver

The whole background takes the cover's colors, the music card sits in the middle and an aura around the screen pulses with the music (without music it breathes slowly in the theme's colors). The password border takes the song's color and lights up as you type. Text follows Omarchy's language. The screensaver shows the cover large with the aura, or a clock when nothing is playing.

| Lock screen | Screensaver |
|---|---|
| ![Lock screen](docs/screenshots/lock.webp) | ![Screensaver](docs/screenshots/screensaver.webp) |

### Windows and terminal

Frosted glass, 18 px corners, dimmed inactive window, a border only with two or more windows, and smooth animations. `foot` terminal with wide padding, `starship` prompt in pills and a compact `fastfetch` with a custom logo.

![Terminal](docs/screenshots/terminal.webp)

### Also

- **Colors that follow the theme:** when you switch themes, the `bruno-colors` hook recolors the menu, notifications, bar panels, prompt and fastfetch.
- Plymouth **boot screen** "bruno" (blurred wallpaper, glass card, rounded password field) and Catppuccin Mocha Dark **cursor**.

## Install

The easiest way is to ask an AI assistant with access to your terminal (Claude Code, for example) to follow [`INSTRUCTIONS-AI.md`](INSTRUCTIONS-AI.md). The guide applies only the visual parts: it leaves your monitors, keybindings, dock and lock timings alone, and keeps a `.bak` copy of everything it replaces. You can also follow it by hand.

**Requirements:** Omarchy 4.5 with Hyprland, `cava`, the Adwaita Mono and JetBrains Mono Nerd fonts, and `sudo` for the boot screen and cursor.

`bruno.bar`, `bruno.clock`, `bruno.menu`, `bruno.osd` and `bruno.workspaces` are modified copies of Omarchy 4.5.0's plugins. With a much newer version, some may fail to load.

## What's in the repo

| Part | Plugin or file | Origin |
|---|---|---|
| Island bar | `plugins/bruno.bar` | clone of `omarchy.bar` |
| Workspaces | `plugins/bruno.workspaces` | clone of `omarchy.workspaces` |
| Clock that moves aside for music | `plugins/bruno.clock` | clone of `omarchy.clock` |
| Player | `plugins/bruno.music` | original |
| Control center | `plugins/bruno.control` | original |
| Menu | `plugins/bruno.menu` | clone of `omarchy.menu` |
| Volume and brightness notices | `plugins/bruno.osd` | clone of `omarchy.osd` |
| Lock screen and screensaver | `plugins/bibek.lock` | [omarchy-better-lock](https://github.com/BibekBhusal0/omarchy-better-lock) by Bibek Bhusal (MIT), with changes |
| Performance in one icon | `plugins/skyhonnor.performance` | [omarchy-performance](https://github.com/SkyHonnor/omarchy-performance) by SkyHonnor (MIT), `compact` option |
| Bar layout and active plugins | `config/omarchy/shell.json` | |
| Menu, notification and bar panel glass | `config/omarchy/shell.toml` | |
| Lock screen options | `config/omarchy/lock.json` | |
| Gaps, animations, dimming, borders | `config/hypr/looknfeel.lua` | |
| Corners and cursor | end of `config/hypr/hyprland.lua` | |
| Terminal, prompt, fastfetch | `config/foot/foot.ini`, `config/starship.toml`, `config/fastfetch/` | |
| Colors that follow the theme | `config/omarchy/hooks/theme-set.d/bruno-colors` | original |
| Boot screen and cursor | `config/omarchy/plymouth/` | original |
| Glass, corners, terminal screensaver off | `state/toggles/` | Omarchy toggles |

## License

MIT, see [`LICENSE`](LICENSE). Parts come from Omarchy, omarchy-better-lock and omarchy-performance, also MIT; see [`NOTICE.md`](NOTICE.md).

## For my own computer

`sync.sh` and `restore.sh` keep **my** full setup, personal preferences included. If you want the design, follow [`INSTRUCTIONS-AI.md`](INSTRUCTIONS-AI.md) instead.

Save changes:

```bash
./sync.sh
git status
git commit -am "..." && git push
```

Restore on another computer of mine:

```bash
gh repo clone BrunoAguinaga0/omarchy-afterglow
cd omarchy-afterglow
omarchy pkg add cava
./restore.sh
```

`restore.sh` copies the plugins and config, mirrors Omarchy's toggles exactly as in the repo, applies the theme and wallpaper (`state/theme`, `state/background`), links the Superwhisper plugin if the app is installed and restarts the shell. Everything it replaces is first saved as `*.bak.<timestamp>`. The cursor and boot screen are installed separately with `~/.config/omarchy/plymouth/install.sh` (needs sudo).
