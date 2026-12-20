<div align="center">

# Ubuntu Tahoe Liquid Glass

Modular, reproducible setup scripts for configuring a clean Ubuntu 26.04 LTS (GNOME 50, Wayland) desktop with macOS Tahoe theming and Liquid Glass effects.

<p>
  <img src="https://img.shields.io/badge/Ubuntu-26.04%20LTS-E95420?style=flat-square&logo=ubuntu&logoColor=white" alt="Ubuntu 26.04 LTS">
  <img src="https://img.shields.io/badge/GNOME%20Shell-50.x-4A86CF?style=flat-square&logo=gnome&logoColor=white" alt="GNOME Shell 50">
  <img src="https://img.shields.io/badge/Session-Wayland-FFBC00?style=flat-square&logo=wayland&logoColor=black" alt="Wayland">
  <img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=flat-square" alt="GPL-3.0 License">
  <a href="https://github.com/ReidPu/ubuntu-tahoe-liquid-glass/stargazers"><img src="https://img.shields.io/github/stars/ReidPu/ubuntu-tahoe-liquid-glass?style=flat-square" alt="GitHub Stars"></a>
  <a href="https://github.com/ReidPu/ubuntu-tahoe-liquid-glass/issues"><img src="https://img.shields.io/github/issues/ReidPu/ubuntu-tahoe-liquid-glass?style=flat-square" alt="GitHub Issues"></a>
</p>

<p>
  <strong>English</strong> | <a href="README_zh.md">简体中文</a>
</p>

<p>
  <a href="#live-demos">Live Demos</a> •
  <a href="#screenshots">Screenshots</a> •
  <a href="#highlights">Highlights</a> •
  <a href="#quick-start">Quick Start</a> •
  <a href="#modular-scripts">Scripts</a> •
  <a href="#customization-recipes">Tweaks</a> •
  <a href="#faq--troubleshooting">FAQ</a> •
  <a href="#uninstall">Uninstall</a>
</p>

</div>

---

## Live Demos

| Dhruva Dock Hover Zoom & Magic-Lamp Minimize | Liquid Glass Calendar & Notification Center |
| :---: | :---: |
| <img src="assets/demos/dock.gif" alt="Dhruva Dock Demo" width="100%"> | <img src="assets/demos/notification-window.gif" alt="Notification Center Demo" width="100%"> |
| [Watch HD MP4](assets/Dock.mp4) | [Watch HD MP4](assets/Notification%20window.mp4) |

## Screenshots

![Pill Liquid Glass Top Bar](assets/screenshots/Top%20bar.png)

| Overview & Blurred Wallpaper | Dhruva Dock Right-Click Glass Menu & Window Previews |
| :---: | :---: |
| ![Overview & Blurred Wallpaper](assets/screenshots/Application%20backend.png) | ![Dhruva Dock Right-Click Glass Menu & Window Previews](assets/screenshots/Application%20shortcut%20window.png) |

| Quick Settings | Desktop Glass Widgets |
| :---: | :---: |
| ![Quick Settings](assets/screenshots/Quick%20Settings.png) | ![Desktop Glass Widgets](assets/screenshots/Desktop%20widgets.png) |

<details>
<summary><strong>More UI Screenshots</strong> (App Grid, GTK4 Window, Vitals Menu, Glass Clock, Notification Banner)</summary>

<br>

| App Grid | MacTahoe GTK4 / Libadwaita Window |
| :---: | :---: |
| ![App Grid](assets/screenshots/Application%20list.png) | ![MacTahoe GTK4 / Libadwaita Window](assets/screenshots/Application%20window%20%28focus%29.png) |

| Top Bar Vitals Glass Menu | Desktop Glass Clock |
| :---: | :---: |
| ![Top Bar Vitals Glass Menu](assets/screenshots/Menu.png) | ![Desktop Glass Clock](assets/screenshots/Desktop%20clock.png) |

![Liquid Glass Notification](assets/screenshots/Message%20notification.png)

</details>

## Highlights

- **Liquid Glass Surfaces**: Pill top bar, dark-tinted (`#141418`) Quick Settings, frosted Calendar and Notification cards, translucent desktop right-click menu, desktop glass clock, desktop widgets (`weather`, `events`, `media`), and the built-in glass Launcher on `Alt+Space` (keeps your `Super+Space` input switcher).
- **Bundled Source Patches** ([`patches/`](patches/)): Applied idempotently with automatic `.pre-local-patch.bak` backups on first modification:
  - `extraPopupGlassManager.js`: Extends native `liquid-glass` GLSL `BackdropGlass` refraction to the `Super+Space` SwitcherPopup and `Dhruva` Dock right-click menu, layered between `bigPreviewContainer` and `menuContainer` so hover previews do not slice the glass card.
  - `ThumbnailFrameEffect` shader (`WindowThumbnailBuilder.js`): Renders Dock right-click window previews proportional to the window's desktop shape (`0px` corners for maximized/fullscreen windows, proportionally scaled radius for floating windows) with an anti-aliased `1px` border composited directly over the outermost pixel to avoid gaps under fractional scaling.
  - `PeekManager.js`: Aligns non-minimized hover previews 1:1 with `buffer_rect` (opacity fade only, without offset ghosting) and crops Wayland/GTK4 CSD shadow margins on minimized previews.
- **Bundled `focus-tiling-opacity@local` Extension** ([`extensions/focus-tiling-opacity@local/`](extensions/focus-tiling-opacity@local/)): Dynamic window opacity (`98%` focused, `82%` unfocused, `100%` maximized/fullscreen), a `#1a1a1e` top-bar backdrop when a window maximizes or touches the top edge, Ubuntu's native long-short pill Activities indicator, and frosted Calendar/Notification cards via `ORIGIN_USER` Shell CSS.
- **Non-destructive GTK4 Overrides** ([`styles/tahoe-gtk4-overrides.css`](styles/tahoe-gtk4-overrides.css)): Leaves generated `gtk-Dark.css` unmodified and loads glossy dark-canvas sliders and switches through 2-line `@import` wrappers.
- **`Blur my Shell` and `Dhruva` Dock Setup**: `Blur my Shell` is enabled only for **Overview & App Grid** (with other conflicting modules disabled). `Dhruva` runs in dock-only mode with native `magic-lamp` minimize animation, `fluid` hover zoom (`1.4×`), and Ubuntu's Circle of Friends Show Apps icon.
- **Self-Contained Runtime Assets**: Runtime files (`focus-tiling-opacity@local`, `tahoe-gtk4-overrides.css`, `extraPopupGlassManager.js`) are copied into user directories, so deleting the cloned repo afterward does not break your desktop.
- **Isolated Dual Wayland Sessions & Rollback**: Optional `Ubuntu (macOS Tahoe)` vs `Ubuntu (Vanilla)` session switcher on GDM (keeps pinned Dock apps and input shortcuts shared), plus [`uninstall.sh`](uninstall.sh) to restore your pre-install baseline.

## Requirements

- Ubuntu 26.04 LTS
- GNOME Shell 50.x on Wayland
- Active internet connection (for APT packages, pinned GitHub commits, and `extensions.gnome.org` extensions)
- Standard (non-root) user with `sudo` access (**do not** run `./install.sh` with `sudo`; it invokes `sudo` only for system-level steps)

> On other Ubuntu or GNOME releases, the preflight check exits without making changes; pass `--force` to override it.

## Quick Start

```bash
git clone https://github.com/ReidPu/ubuntu-tahoe-liquid-glass.git
cd ubuntu-tahoe-liquid-glass
chmod +x install.sh uninstall.sh scripts/*.sh patches/patch-liquid-glass-dhruva.py session/*
./install.sh
```

Common non-interactive presets:

```bash
./install.sh --all         # Full install (all extras + GDM theme + dual sessions)
./install.sh --core-only   # Core Tahoe + Liquid Glass stack only (no extras, GDM, or dual sessions)
```

### Installer Flags

| Flag | Description |
|---|---|
| `--all` | Non-interactive full install (all extras + GDM theme + dual sessions) |
| `--core-only` | Core Tahoe + Liquid Glass stack only (no extras, GDM, or dual sessions) |
| `--extras <all\|curated\|none>` | Optional extensions tier (`curated` = `compiz-windows-effect` + `Vitals`) |
| `--with-gdm` / `--no-gdm` | Enable or skip WhiteSur GDM login screen theming |
| `--gdm-wallpaper <path>` | Custom image for the GDM login screen |
| `--with-dual-session` / `--no-dual-session` | Enable or skip isolated Tahoe vs Vanilla Wayland sessions |
| `--keep-wallpaper` | Keep your existing desktop wallpaper instead of switching to Tahoe 5K dark |
| `-y, --yes` | Accept defaults without interactive prompts |
| `--force` | Bypass Ubuntu 26.04 / GNOME 50 / Wayland preflight check |

## Modular Scripts

Every phase can be executed standalone in order:

| Script | Purpose |
|---|---|
| [`scripts/00-backup.sh`](scripts/00-backup.sh) | Idempotent pre-install baseline backup (`~/.local/share/ubuntu-tahoe-liquid-glass/backup`) |
| [`scripts/01-deps.sh`](scripts/01-deps.sh) | Install required APT dependencies (`git`, `sassc`, `imagemagick`, `gnome-shell-extensions`, etc.) |
| [`scripts/02-themes-wallpapers.sh`](scripts/02-themes-wallpapers.sh) | Install MacTahoe GTK/Shell/Icons, GTK4 CSS overrides, WhiteSur cursors, Tahoe 5K wallpapers |
| [`scripts/03-extensions.sh`](scripts/03-extensions.sh) | Install pinned `liquid-glass`, `dhruva`, bundled `focus-tiling-opacity@local`, `blur-my-shell`, and optional extensions |
| [`scripts/04-patches-and-config.sh`](scripts/04-patches-and-config.sh) | Apply local patches and write tuned `dconf` settings (preserves pinned Dock apps & input shortcuts) |
| [`scripts/05-gdm-theme.sh`](scripts/05-gdm-theme.sh) | Theme GDM login screen with backup + `gresource` verification (auto-restores on error) |
| [`scripts/06-dual-session.sh`](scripts/06-dual-session.sh) | Set up isolated `Ubuntu (macOS Tahoe)` and `Ubuntu (Vanilla)` Wayland sessions via `dpkg-divert` |

## Pinned Upstream Versions

| Component | Repository | Pinned Commit SHA |
|---|---|---|
| MacTahoe GTK Theme | [vinceliuice/MacTahoe-gtk-theme](https://github.com/vinceliuice/MacTahoe-gtk-theme) | `1e45e19f510edb8cde18fa84d6cd5319f60b086b` |
| MacTahoe Icon Theme | [vinceliuice/MacTahoe-icon-theme](https://github.com/vinceliuice/MacTahoe-icon-theme) | `839848b9a8a38a92a6936e30c4abe35cc6f2546d` |
| WhiteSur Cursors | [vinceliuice/WhiteSur-cursors](https://github.com/vinceliuice/WhiteSur-cursors) | `e190baf618ed95ee217d2fd45589bd309b37672b` |
| WhiteSur GTK Theme (GDM) | [vinceliuice/WhiteSur-gtk-theme](https://github.com/vinceliuice/WhiteSur-gtk-theme) | `d5782652d412137e26fb8ff55b55a5572e4c6995` |
| Tahoe 5K Wallpapers | [kayozxo/GNOME-macOS-Tahoe](https://github.com/kayozxo/GNOME-macOS-Tahoe) | `6eb17c244fdefb02e81e77128ac5f1be1bb162ee` |
| Liquid Glass | [ryohsuke1231/liquid-glass](https://github.com/ryohsuke1231/liquid-glass) | `daece891f125dc8c0a5a13155f7ac3e0880b16fe` |
| Dhruva Dock | [narkagni/dhruva](https://github.com/narkagni/dhruva) | `74b298dc37bdff5da2b7d29a96695d247bd244b9` |

> Tip: Disable auto-updates for `liquid-glass` and `dhruva` in GNOME Extensions so upstream updates do not overwrite the pinned source and local patches.

## Customization Recipes

After installation, **log out and log back in once** so GNOME Shell 50 loads all new ES modules and shaders (if dual sessions are enabled, pick Ubuntu (macOS Tahoe) via the gear icon on the login screen).

- **Change desktop wallpaper:** Open **Settings → Appearance → Background** (`Tahoe` wallpapers are registered in the system picker, or add any custom image).
- **Change GDM login wallpaper:**
  ```bash
  ./scripts/05-gdm-theme.sh --gdm-wallpaper /path/to/wallpaper.jpg
  ```
- **Switch blur algorithm** (Dual Kawase reduces GPU load on high-refresh displays):
  ```bash
  dconf write /org/gnome/shell/extensions/liquid-glass/blur-method 1   # 0=Gaussian, 1=Dual Kawase
  ```
- **Tune Dock hover zoom & hide behavior:**
  ```bash
  dconf write /org/gnome/shell/extensions/dhruva/hover-zoom-factor 1.15
  dconf write /org/gnome/shell/extensions/dhruva/hide-mode "'none'"    # 'intelligent' | 'none' | 'always'
  ```
- **Toggle desktop clock, widgets, or built-in launcher:**
  ```bash
  dconf write /org/gnome/shell/extensions/liquid-glass/enable-glass-clock false
  dconf write /org/gnome/shell/extensions/liquid-glass/enable-desktop-widgets false
  dconf write /org/gnome/shell/extensions/liquid-glass/enable-launcher false
  ```
- **Set your Weather city:** Open **Liquid Glass Preferences → Desktop Widgets → Weather**.
- **Check or re-apply local patches:**
  ```bash
  python3 ./patches/patch-liquid-glass-dhruva.py --check
  python3 ./patches/patch-liquid-glass-dhruva.py
  ```

## FAQ & Troubleshooting

<details>
<summary><strong>Why do I need to log out and back in after running install.sh?</strong></summary>

GNOME Shell 50 on Wayland caches loaded ES modules and does not support in-place Shell restarts (`Alt+F2` → `r`). Logging out and signing back in loads `liquid-glass`, `dhruva`, `focus-tiling-opacity@local`, and the custom shaders.
</details>

<details>
<summary><strong>Why did the local patches disappear after updating extensions?</strong></summary>

Automatic updates from `extensions.gnome.org` overwrite the pinned source directories of `liquid-glass` and `dhruva`. Disable auto-updates for those two extensions, or re-run `./scripts/03-extensions.sh` followed by `./scripts/04-patches-and-config.sh`.
</details>

<details>
<summary><strong>How do I switch between macOS Tahoe and stock Ubuntu?</strong></summary>

If you enabled dual sessions, click the gear icon on the GDM login screen and choose **Ubuntu (macOS Tahoe)** or **Ubuntu (Vanilla)**. Themes, extensions, wallpaper, and `gtk-4.0` switch automatically while your pinned Dock apps and keyboard shortcuts stay shared.
</details>

<details>
<summary><strong>Some Snap apps are missing window control buttons or look unthemed.</strong></summary>

Copy the Snap app's `.desktop` file into `~/.local/share/applications/` and prepend `env GTK_THEME=Yaru-dark` (native Wayland) or force XWayland (`env -u WAYLAND_DISPLAY GDK_BACKEND=x11`) on its `Exec=` line, then run `update-desktop-database ~/.local/share/applications`.
</details>

<details>
<summary><strong>How do I inspect GNOME Shell errors if something looks off?</strong></summary>

```bash
journalctl --user -b -u org.gnome.Shell@wayland.service --no-pager | grep -iE "JS ERROR|Exception|CSS error"
```
</details>

## Uninstall

```bash
./uninstall.sh
```

Optional flags: `--yes` (skip confirmation), `--keep-themes` (keep downloaded theme/icon/cursor directories).

Then log out and log back in. Your original `dconf` settings, `~/.config/gtk-4.0`, wallpaper, GDM `gresource`, stock `ubuntu.desktop` session, and any pre-existing extensions are restored from `~/.local/share/ubuntu-tahoe-liquid-glass/backup/`.

## Credits & License

Thanks to the upstream authors:
- [vinceliuice](https://github.com/vinceliuice): `MacTahoe-gtk-theme`, `MacTahoe-icon-theme`, `WhiteSur-cursors`, `WhiteSur-gtk-theme`
- [kayozxo](https://github.com/kayozxo): `GNOME-macOS-Tahoe` wallpapers
- [ryohsuke1231](https://github.com/ryohsuke1231): `liquid-glass`
- [narkagni](https://github.com/narkagni): `dhruva`
- [aunetx](https://github.com/aunetx): `blur-my-shell`

Released under the GNU General Public License v3.0. See [LICENSE](LICENSE). Upstream components remain under their respective licenses.
