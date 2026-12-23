# Changelog

All notable changes to **Lunaris**, the desktop made of two repositories released together:
[`lunaris`](https://github.com/shahinabdi/lunaris) (configs, sidebar, installer — formerly `dwm-dotfiles`) and
[`lunaris-dwm`](https://github.com/shahinabdi/lunaris-dwm) (the window manager and its helper scripts — formerly `dwm`).
Website: <https://lunaris.shahinabdi.com>.
Both repos carry the same version tags.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/) (0.x: still moving fast, things may change between versions).

Update an existing install: sidebar → ⚙ Settings → **Updates**, or `lunaris-update apply` (from 0.7.0; before that: `git pull` in both repos, then `./install.sh`).

---

## [0.12.1] — 2026-12-23 · NixOS next to Plasma

### Fixed
- NixOS: enabling `programs.lunaris` on a system that also runs Plasma 6 (what the NixOS installer sets up) failed
  with `services.displayManager.defaultSession has conflicting definition values`. dwm is now the default session
  ahead of a desktop's own default; a `services.displayManager.defaultSession` you set yourself still wins.
- NixOS: a keyboard layout already set in `configuration.nix` (the NixOS installer writes one) no longer conflicts
  with `programs.lunaris.layouts`. Yours is used on the login screen, the dwm session still switches to
  `programs.lunaris.layouts`, and a warning says so.
- NixOS with Plasma 6: Lunaris no longer switches the Plasma session's Qt theme to qt5ct; the dwm session still
  uses qt5ct.

### Upgrade note
- NixOS: `nix flake update lunaris` in your system flake, then `sudo nixos-rebuild switch`. If you added
  `services.displayManager.defaultSession = "dwm";` as a workaround, you can remove it.
- Arch and Gentoo: nothing changes.

---

## [0.12.0] — 2026-12-22 · NixOS support

### Added
- **NixOS**: the `lunaris` repo is now a flake with a NixOS module, `programs.lunaris` (`enable`, `keyboard`,
  `layouts`, `apps`, `unfreeApps`, `sddm`, `users`, `package`). It installs what `install.sh` installs on Arch and
  Gentoo — the same packages from nixpkgs, fonts, X11 with the dwm session, SDDM with the Sugar Candy theme,
  touchpad, keyboard layouts, NetworkManager, Bluetooth, PipeWire, monitor hotplug (autorandr + `dwm-autorandr`),
  external monitor brightness (i2c) and the picom / clipmenud user units. dwm comes from the new `lunaris-dwm` flake,
  built for your keyboard profile. VS Code and Obsidian need `nixpkgs.config.allowUnfree` (an assertion says so, or
  `unfreeApps = false`). Guide: `NIXOS.md`.
- `install.sh` detects NixOS and does only the per-user part there (configs, keyboard profile, noise-cancelling
  mic, links of the Lunaris commands in `~/.local/bin`); without the module it prints the snippet to add.
- `lunaris-dwm`: `flake.nix` with the `lunaris-dwm` package (`lunaris-dwm-azerty` / `lunaris-dwm-qwerty`), an overlay
  and a dev shell; the helper scripts and `xkb-group` are installed next to dwm, with their tools on `PATH`.
- `dwm-dev build` on NixOS: a user-local build of your `~/lunaris-dwm` checkout with Nix (`~/.local/bin/dwm`, no
  sudo); without a checkout it explains how to change `programs.lunaris.keyboard` and rebuild.

### Changed
- `lunaris-update` on NixOS updates the configs only and says how to update the system
  (`nix flake update lunaris && sudo nixos-rebuild switch`); a `lunaris-dwm` checkout is optional there.
- `dwm-keyboard` without a saved profile uses the NixOS module's keyboard.

### Fixed
- Configs with paths that only exist on Arch / Gentoo: `picom.service` (`/usr/bin/picom` → `/usr/bin/env picom`), the
  `fastfetch` wrapper (`/usr/bin/fastfetch`), the autorandr `postswitch` `PATH`; `dwm-lock`, `dwm-power` and
  `dwm-monitor` find the other Lunaris commands on `PATH` when they are not in `~/.local/bin`.
- `install.sh` stopped silently right after *Configs* when Thunar had never been opened (no
  `~/.config/Thunar/uca.xml`): `dwm-term setup` failed there. It no longer fails, and `install.sh` goes on if it
  does. Hit every NixOS install, and Arch / Gentoo re-runs before Thunar was first opened or with `--no-apps`.
- Changing the font size restarts notifications when `dunstctl reload` fails, also on NixOS (where the dunst process
  is `.dunst-wrapped`).

### Upgrade note
- Arch and Gentoo: nothing to do (`install.sh` behaves as before). The updated `picom.service` and `fastfetch`
  wrapper are deployed by the update like any config.

---

## [0.11.0] — 2026-11-27 · Gentoo support, per-screen monitors, one repo

### Added
- **Drop-down menus for each screen** (Settings → Monitors): *Resolution* (every mode the screen has), *Refresh rate*
  (the rates of that resolution, e.g. 99.98 Hz instead of 59.97 Hz) and *Scale* (100–250 %). Settings → Screen & bar
  uses drop-downs too (screen, scale, resolution). `dwm-monitor mode DisplayPort-0 3440x1440 99.98`.
- **Default monitor layout**: Settings → Monitors → Saved layouts → ★ makes a layout the default; it is loaded at
  every login when its screens are connected (before, the screens came up in the driver's order and the layout had
  to be applied again). Without a default, a saved layout matching the screens is used. `dwm-monitor default main`,
  `dwm-monitor default off`.
- **Brightness of external monitors**: Sidebar → **Brightness** has a slider for every screen (laptop panel and
  each external monitor, over DDC/CI with `ddcutil`) plus *All screens*; the brightness keys change every screen.
  `dwm-bright list`, `dwm-bright set HDMI-A-0 40`, `dwm-bright set all +10`; `dwm-bright doctor` explains what is
  missing. The installer adds `ddcutil`, loads `i2c-dev` at boot and gives your user access to `/dev/i2c-*`
  (`i2c` group: log in again once). DDC/CI must be on in the monitor's own menu (it usually is).
- **Per-screen scaling**: every monitor has its own scale (e.g. a 4K panel at 175 %, the others at 100 %) instead of
  one scale for the primary only. Sidebar → ⚙ Settings → **Screen & bar** (pick the screen, then the scale) or
  **Monitors** (a scale row on each screen); `Mod+Shift+d` asks which screen; `dwm-display scale 150 HDMI-A-0`
  (`all` for every screen). The bar, windows and menus on that screen follow its scale; scales are saved per output
  and re-applied at login.
- **Drag screens with the mouse**: the arrangement map in Settings → Monitors is now interactive: drag a screen and it
  snaps (magnet) to the other screens' edges and lines up with their edges or centres; drop it and the layout is
  applied. A screen dropped in empty space sticks to the nearest one, overlaps are pushed apart.
  `dwm-monitor set <out>=<x>,<y> …` does the same from a terminal.
- **Gentoo with OpenRC + elogind**: `install.sh` detects Gentoo and installs with `emerge` (`::gentoo`, the GURU
  overlay for Quickshell / brightnessctl / Nerd Fonts / adw-gtk3, `another-brave-overlay` for Brave), with Lunaris'
  USE flags, keywords and licenses in `/etc/portage/package.*/lunaris`; enables dbus, elogind, NetworkManager,
  Bluetooth and SDDM (Sugar Candy) through OpenRC; downloads what Gentoo doesn't package (capitaine-cursors,
  Vazirmatn, xcolor via cargo). Guide: `GENTOO.md`.
- `lunaris-svc`: picom, clipmenud and PipeWire are started the same way on every init system (systemd user units,
  or supervised background processes of the X session without systemd).
- Weekly update check without systemd: `lunaris-update autocheck --loop`, toggled with `lunaris-update timer on|off`.

### Changed
- **One repo for Arch and Gentoo**: `lunaris-gentoo` is merged into `lunaris`; `install.sh` picks the distro.
  Gentoo clones: `git remote set-url origin https://github.com/shahinabdi/lunaris.git`.
- When a screen changes size (scale or resolution) the others are moved so screens that touched still touch, on the
  same side and with the same alignment, and none overlap (before: the others kept their position, leaving gaps or
  overlapping screens).
- `~/.xinitrc` works without systemd (session D-Bus, `lunaris-svc start-all`, qt6ct when qt5ct isn't installed).
- Suspend / reboot / shut down use `loginctl` (elogind) when there is no systemd.

### Fixed
- **Tearing on a scaled screen** with AMD's X driver (`xf86-video-amdgpu`, what Gentoo installs): TearFree is
  turned on for scaled screens only, after every layout change and at login (`dwm-monitor tearfree`).
- **Emoji showed as empty boxes** (VS Code, kitty, …): no emoji font was installed. Added `noto-fonts-emoji` (Arch) /
  `media-fonts/noto-emoji` (Gentoo) to the core packages. Existing installs: `sudo pacman -S noto-fonts-emoji`.
- **Wallpaper spread over all the screens** when `feh` is built without Xinerama (Gentoo's default): `dwm-wall` now draws
  each screen's part itself (python-pillow) so every screen gets the whole image (fill / fit / center / tile per screen).
- Monitors: the resolution of a scaled screen was shown as its scaled size (e.g. 2194x1234 instead of 3840x2160).
- `install.sh` exited silently on a fresh install (no `~/.config/dwm-dev.conf` yet).

### Upgrade note
- New packages (emoji font, `ddcutil`): the update says *System files / packages changed* and offers to run
  `./install.sh --no-apps`: answer yes. Log out and in once afterwards (access to external monitors' brightness).
- Gentoo users who cloned `lunaris-gentoo`: `git -C ~/lunaris-gentoo remote set-url origin https://github.com/shahinabdi/lunaris.git`.

---

## [0.10.0] — 2026-11-14 · Calendar, bar tooltips, CPU & RAM on the bar

### Added
- **Calendar**: a click on the date / clock opens a real calendar under the bar instead of a text notification:
  month grid (Monday first) with week numbers, today highlighted, weekends in purple, ‹ › / *Today* / scroll or
  ← → to change month, and today's date in full — also in the **Persian (Jalali) calendar**. Click again or Esc closes.
- **Tooltips on the bar**: hover an item to see its details — Wi-Fi network, signal and IP; volume / microphone
  level and device; battery time left, power draw and health; keyboard layouts; date and week; notifications; CPU,
  temperature, memory and the busiest apps — plus what clicks do.
- **CPU and RAM on the bar** (`󰻠 8%  󰍛 22%`): click for htop, right click for the System card. Can be hidden in
  Settings → Bar items (*CPU & memory*).

### Changed
- The bar is tidier: Wi-Fi / Ethernet show only their icon; the network name moved to the tooltip.

### Fixed
- **Low battery warning repeated every 5 seconds** (thousands of saved notifications): it now warns once per
  discharge below 15 % and again only after charging.

### Upgrade note
- Tooltips need the new dwm: the update rebuilds it (or sidebar → ⚙ Settings → DWM → Rebuild).

---

## [0.9.0] — 2026-11-14 · System monitor

### Added
- **System card** in the sidebar (`Super + A`, under Audio): CPU usage and temperature, memory (and swap),
  disk usage of `/`, load, and the three busiest apps right now — refreshed every 3 s while the sidebar is open,
  bars turn yellow above 75 % and red above 90 %.
- **htop in one click**: the *htop* button (or a click on the card) opens htop in your default terminal.
  `dwm-sysinfo` / `dwm-sysinfo htop` in a terminal.
- `htop` added to the core packages.

### Notes
- If Super+Shift+Q still logs out without asking, your installed dwm predates 0.8.0: sidebar → ⚙ Settings → DWM →
  **Rebuild** once.

---

## [0.8.0] — 2026-11-13 · Default terminal, safe log out

### Added
- **Default terminal** (sidebar → ⚙ Settings → **Terminal**): pick one of the installed terminals (kitty by default;
  alacritty, ghostty, wezterm, st, xterm, urxvt, Xfce Terminal, Konsole, GNOME Terminal appear when installed).
  It is used everywhere: Mod+Return, terminal apps started from the launcher (htop, vim…), `$TERMINAL`, Thunar's
  *Open Terminal Here* and Lunaris's own windows (rebuild, update, nmtui). The workspace rule moves with it.
  `dwm-term` (`get`, `list`, `set <name>`) in a terminal.
- **Log out asks first**: Mod+Shift+Q (quit dwm) opens a small *Cancel / Log out* dialog — Cancel is selected,
  Escape cancels — so a stray key press no longer closes every app.

### Fixed
- Terminal apps from the launcher (htop, vim…) opened in **st** instead of kitty (rofi had no terminal set and
  picked the first one it found).
- Screenshot notification **Show in folder** opened the folder in a terminal: it now opens **Thunar** on the
  Screenshots folder, and folders open in Thunar by default (kitty had registered itself for folders).

### Upgrade note
- dwm is rebuilt by the update (new Mod+Return / Mod+Shift+Q bindings). Log out and in once (or restart dwm in
  place) so `$TERMINAL` is set for apps started from the session.

---

## [0.7.0] — 2026-11-13 · Updates, Lunaris name

### Added
- **Updates**: Lunaris checks for a new version every Tuesday (and at the next login if the computer was off)
  and shows a notification with an **Update now** button.
  - Sidebar → ⚙ Settings → **Updates** (at the top): installed version, **Check now**, **Update to vX**, what's new,
    and the *Check every Tuesday* switch. A dot on the ⚙ gear tells you an update is waiting.
  - The update runs in a terminal: it pulls both repos, redeploys only the configs that changed (yours are backed
    up first), adds new commands, rebuilds dwm only when its source changed (asks for your password) and restarts
    it in place. A repo with local changes is never overwritten.
  - `lunaris-update check | apply | notes | timer on|off` in a terminal.
- Website: <https://lunaris.shahinabdi.com>.

### Changed
- **The project is now called Lunaris.** Repositories: `dwm-dotfiles` → **`lunaris`**, `dwm` → **`lunaris-dwm`**
  (old GitHub links redirect). New installs clone dwm to `~/lunaris-dwm`; existing installs keep their folder.
  Settings paths (`~/.config/dwm-btw/…`, `~/.config/dwm-btw.conf`) are unchanged.

### Fixed
- **Second monitor stayed off after the screens blanked.** A monitor in deep sleep reports itself as unplugged;
  autorandr then switched to "laptop only" and the monitor never got a signal to wake up. `dwm-autorandr` now waits
  while the screens are off and decides once they wake up (a monitor that was really unplugged is still handled).
  Install: `./install.sh` again (or just update: it lists the system file and offers to run the installer).

---

## [0.6.0] — 2026-11-13 · Workspace editor

### Added
- **Workspaces page** (`Super + A` → ⚙ → Workspaces): change each workspace's icon and which apps open on
  it without touching code.
  - Icon: type text, pick one of 32 built-in icons, or paste any icon from the
    [Nerd Fonts cheat sheet](https://www.nerdfonts.com/cheat-sheet) (linked on the page).
  - Apps: add / edit / remove; pick the app from the open windows or by clicking its window;
    optional "title contains"; workspace 1–10 or *any*; jump there or open quietly; floating.
  - **Apply** restarts dwm in place (windows stay); **Reset to defaults**.
  - Tips on the page: several apps on one workspace (kitty, vim, htop…), terminal programs with their own
    class (`kitty --class htop -e htop`), exact matches (`=obs`).
- dwm reads `~/.config/dwm-btw/workspaces.conf` at start / in-place restart. Without it, the built-in
  `tags.h` / `rules.h` are used exactly as before.
- `dwm-workspaces` command: `get`, `save`, `icon`, `add`, `rm`, `windows`, `pick`, `apply`, `reset`.

### Changed
- The page warns when the running dwm is older than this feature and offers **Rebuild dwm now** (once).

### Upgrade note
- Rebuild dwm once (Settings → DWM → Rebuild, or the button on the Workspaces page).

---

## [0.5.0] — 2026-11-13 · Notifications, Bluetooth, microphone

### Added
- **Saved notifications**: every notification is kept until you delete it, even after a reboot
  (`dwm-notif`, stored in `~/.local/share/dwm-btw/notifications.jsonl`). Quick feedback pop-ups
  (volume, brightness, layouts, wallpaper…) are not saved.
- **Notifications card** at the top of the sidebar: the 3 newest, "N new" badge, delete one, **Clear all**
  (asks once), **See all**.
- **Notifications page**: grouped by day, search, filter by app or unread, click to read the whole text,
  delete the filtered ones.
- **Silent mode**: no pop-ups, everything still saved; critical alerts (battery low) still show; stays on
  after a reboot.
- **Cat icon 󰄛 on the bar** with the unread count (bell-off when silent). Left click: Notifications page ·
  middle: clear all · right: silent on/off. Can be hidden in Settings → Bar items.
- **Bluetooth card** that works: on/off, connected devices with battery, *Devices* list (connect /
  disconnect / forget), ↻ search for nearby devices and **Pair** (pair + trust + connect). `dwm-bt` helper.
- **Microphone** volume in the Audio card, next to the output: slider (drag or scroll), mute, device name.

### Changed
- New notification pop-up style: rounded cards with icons, colour by urgency, stacking, max 5 on screen,
  click actions (left: open, middle: close all, right: close).
- Rofi cheat sheet (`Super + Shift + H`) and layout menu: the highlighted row is readable.

### Fixed
- Bluetooth pairing was impossible (adapter not pairable, the card was only an on/off switch).

### Notes
- Keyboards that ask for a PIN still pair with `bluetoothctl` in a terminal.
- New package: `python` (for `dwm-notif` / `dwm-workspaces`).

---

## [0.4.0] — 2026-11-11 · Keyboard profiles, fonts, Persian titles

### Added
- **QWERTY keyboard profile** next to AZERTY (still the default): `./install.sh --keyboard qwerty`
  (`--layouts us,ir`…), `dwm-keyboard set qwerty|azerty`, or Settings → DWM → Keyboard.
  Only the workspace and screen keys change; the cheat sheet follows your profile.
- Font picker lists **all installed fonts** for the interface, with search; terminal and bar lists offer
  monospace fonts only.
- Interface font **Vazirmatn** (Latin + Persian) for GTK, Qt, rofi and notifications.
- Sidebar re-lays itself out after every monitor change (`relayout` IPC, called by autorandr / dwm-monitor).

### Fixed
- **Persian / Arabic window titles** in the bar are shown right-to-left with joined letters (FriBiDi).
- The sidebar overlapped the first screen with two monitors and did not line up with the window gaps.

---

## [0.3.0] — 2026-11-11 · Monitors, fonts, login and lock screen

### Added
- **Multi-monitor**: each screen has its own 10 workspaces; arrangement map, per-screen on/off,
  resolution, position, primary, saved layouts, automatic switching on plug / unplug (autorandr).
- **Settings page** in the sidebar (⚙): bar items on/off, sidebar side / overlay or push / width / margin,
  screen & bar size, fonts, monitors, dwm tools.
- **Nerd Fonts library**: browse ~70 fonts from nerdfonts.com, install / remove in one click; separate
  interface, terminal and bar fonts.
- **Lock screen** (`dwm-lock`): blurred wallpaper, profile picture, name; notifications paused while locked.
- **Login screen**: SDDM Sugar Candy ported to Qt6, Tokyo Night, greeting with your name and picture,
  keyboard-layout chip.
- fastfetch layout that fits the terminal.

### Changed
- Panels (the sidebar) are sticky on every workspace and can reserve space (push mode).

---

## [0.2.0] — 2026-11-11 · Sidebar, layouts, gaps, wallpapers, installer

### Added
- **dwm-dotfiles** (now `lunaris`): one-script installer (`install.sh`, `--dry-run`, `--no-apps`…), configs, `sync.sh`.
- **Quickshell sidebar** (`Super + A`): profile, Wi-Fi, Bluetooth, audio, display, wallpaper, windows,
  screenshot, power.
- **Restart dwm in place** (`Super + Ctrl + Shift + Q`): windows keep their workspaces.
- **App rules**: every app on its own workspace with icons (kitty, Brave, VS Code, Thunar, Mail, Obsidian,
  VLC, OBS); the view jumps to the app.
- **9 layouts**: tile, monocle, floating + bottom stack, centered master, grid, deck, spiral, dwindle;
  layout menu with descriptions (`Super + Shift + L`).
- **Gaps** (inner, outer, smart) for every layout.
- **Wallpaper manager**: thumbnails, next / previous / random, fit mode, slideshow.
- Colour picker (`Super + Shift + C`), profile picture and display name, bar size without rebuild.
- **Tokyo Night everywhere**: bar, GTK 3/4, Qt, kitty, rofi, dunst.

---

## [0.1.0] — 2026-11-10 · First version

### Added
- dwm 6.8 with clickable status bar (keyboard layout, network, volume, microphone, brightness, battery,
  date), media keys, picom (VSync).
- Helper scripts: clipboard history (`dwm-clip`), screenshots (`dwm-shot`), cheat sheet (`dwm-help`),
  controls (`dwm-ctl`), status bar (`dwm-status`).
- French AZERTY ⇄ Persian keyboard layouts.

[0.11.0]: https://github.com/shahinabdi/lunaris/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/shahinabdi/lunaris/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/shahinabdi/lunaris/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/shahinabdi/lunaris/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/shahinabdi/lunaris/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/shahinabdi/lunaris/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/shahinabdi/lunaris/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/shahinabdi/lunaris/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/shahinabdi/lunaris/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/shahinabdi/lunaris/releases/tag/v0.2.0
[0.1.0]: https://github.com/shahinabdi/lunaris-dwm/releases/tag/v0.1.0
