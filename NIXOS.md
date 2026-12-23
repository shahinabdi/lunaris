# Lunaris on NixOS

Lunaris (dwm + Quickshell sidebar + SDDM *Sugar Candy* login screen, Tokyo Night) was born on Arch Linux and
also runs on Gentoo. This guide covers **NixOS** (flakes, unstable / 26.11 and later). The same configs are used on
every distro; what differs is who installs the system part:

- the **NixOS module** of this repo's `flake.nix` (`programs.lunaris`) does everything `install.sh` does with
  `sudo` on Arch and Gentoo: packages, dwm, the login screen, services, system files;
- **`./install.sh`** still does the per-user part: the configs of `manifest.txt`, the keyboard profile, the
  noise-cancelling microphone and a few links in `~/.local/bin`. It detects NixOS (`/etc/NIXOS`) and never
  touches the system.

- [What is different on NixOS](#what-is-different-on-nixos)
- [Install](#install)
- [Module options](#module-options)
- [What install.sh does on NixOS](#what-installsh-does-on-nixos)
- [Packages: Arch → nixpkgs](#packages-arch--nixpkgs)
- [Login screen: SDDM + Sugar Candy](#login-screen-sddm--sugar-candy)
- [User guide](#user-guide)
- [Troubleshooting](#troubleshooting)
- [Uninstall / go back](#uninstall--go-back)
- [For maintainers: what was changed for NixOS](#for-maintainers-what-was-changed-for-nixos)

---

## What is different on NixOS

| | Arch | NixOS |
|---|---|---|
| packages | `pacman` + AUR (`yay`) | `environment.systemPackages` / `fonts.packages` of the module, all from nixpkgs |
| dwm | `make KEYBOARD=… && sudo make install` → `/usr/local/bin/dwm` | the `lunaris-dwm` flake (input of this flake), built with `programs.lunaris.keyboard` |
| helper scripts (`dwm-*`, `lunaris-*`) | links `~/.local/bin` → `~/lunaris-dwm/scripts` | in the system profile (`/run/current-system/sw/bin`); `~/.local/bin` links point there |
| keyboard layout (system) | `localectl set-x11-keymap` | `services.xserver.xkb.layout` (= `programs.lunaris.layouts`) |
| touchpad | `/etc/X11/xorg.conf.d/30-touchpad.conf` | `services.libinput.touchpad` (tap, `lrm`, natural scrolling) |
| login screen | `/etc/sddm.conf.d/10-dwm-btw.conf` + theme in `/usr/share/sddm/themes` | `services.displayManager.sddm` with the theme as a Nix package |
| dwm session | `/usr/local/bin/dwm-session` + `/usr/local/share/xsessions/dwm.desktop` | the same two files as the `lunaris-session` package (`services.displayManager.sessionPackages`) |
| monitor hotplug | `autorandr.service` + override → `dwm-autorandr` | `services.autorandr`, `ExecStart` replaced by `dwm-autorandr` |
| external monitor brightness | `i2c-dev`, `i2c` group, `60-lunaris-i2c.rules` | `hardware.i2c.enable` (same rule, module, group) |
| services | `systemctl enable` NetworkManager, bluetooth, PipeWire, SDDM | `networking.networkmanager`, `hardware.bluetooth`, `services.pipewire`, SDDM |
| groups (`i2c`, `video`) | `usermod -aG` | `programs.lunaris.users = [ "you" ];` |
| user services (picom, clipmenud, PipeWire) | systemd user units | the same (the module also ships picom / clipmenud units) |
| updates | `lunaris-update apply` (both repos, rebuilds dwm) | `lunaris-update apply` for the configs, then `nix flake update` + `nixos-rebuild switch` |
| unfree apps | AUR | `nixpkgs.config.allowUnfree` (VS Code, Obsidian) |

## Install

**1. Add the flake to your system configuration.** In the `flake.nix` of your NixOS configuration
(`/etc/nixos/flake.nix` or wherever you keep it):

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    lunaris = {
      url = "github:shahinabdi/lunaris";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, lunaris, ... }: {
    nixosConfigurations.my-laptop = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        lunaris.nixosModules.default
      ];
    };
  };
}
```

`lunaris-dwm` is an input of the `lunaris` flake and follows the same `nixpkgs`; you don't need to add it yourself
(add `inputs.lunaris.inputs.lunaris-dwm.url = "…"` to use your own fork).

**2. Turn it on** in `configuration.nix`:

```nix
{
  nixpkgs.config.allowUnfree = true;   # VS Code and Obsidian (or: programs.lunaris.unfreeApps = false;)

  programs.lunaris = {
    enable = true;
    keyboard = "azerty";           # or "qwerty"
    # layouts = "fr,ir";           # default: fr,ir (azerty) / us,ir (qwerty)
    users = [ "alice" ];           # video, i2c and networkmanager groups
  };
}
```

**3. Rebuild:**

```sh
sudo nixos-rebuild switch --flake /etc/nixos#my-laptop
```

**4. The per-user part** (configs, keyboard profile, microphone), as your normal user:

```sh
git clone https://github.com/shahinabdi/lunaris.git ~/lunaris
cd ~/lunaris
./install.sh --dry-run    # see what it would do
./install.sh              # the keyboard comes from programs.lunaris.keyboard
```

Then reboot (SDDM starts and shows the **dwm** session), or `sudo systemctl restart display-manager`.
With `sddm = false`: log in on a TTY and run `startx`.

After the first login run `./install.sh --configs` once more: it creates the noise-cancelling microphone, which
needs PipeWire running.

If you run `./install.sh` before the module is enabled it says so, prints the snippet above with your options
(`--keyboard`, `--layouts`, `--no-apps`, `--no-sddm` are turned into module options) and only deploys the configs.

## Module options

All under `programs.lunaris`:

| Option | Default | install.sh equivalent | Effect |
|---|---|---|---|
| `enable` | `false` | — | the whole desktop |
| `keyboard` | `"azerty"` | `--keyboard` | which keys the workspace / screen shortcuts use; compiled into dwm |
| `layouts` | `"fr,ir"` (`"us,ir"` with qwerty) | `--layouts` | X keyboard layouts (`services.xserver.xkb.layout`), Mod+Space cycles |
| `apps` | `true` | `--no-apps` = `false` | Thunar, Brave, Proton Mail, OBS Studio, the Vazirmatn font |
| `unfreeApps` | `= apps` | (AUR / licences) | VS Code and Obsidian; needs `nixpkgs.config.allowUnfree` (an assertion tells you) |
| `sddm` | `true` | `--no-sddm` = `false` | SDDM + Sugar Candy + the dwm session; `false` = `startx` |
| `users` | `[ ]` | `usermod -aG i2c` | users added to `video`, `i2c`, `networkmanager` |
| `package` | lunaris-dwm with `keyboard` | `DWM_DIR` | the dwm package (dwm + helper scripts) |

What the module sets besides packages (most with `mkDefault`, so you can override them): `services.xserver`
(+ `xkb`, `startx` when `sddm = false`), `services.displayManager.sddm`, `services.libinput.touchpad`,
`networking.networkmanager`, `hardware.bluetooth`, `services.pipewire` (ALSA, PulseAudio, WirePlumber),
`security.rtkit`, `hardware.i2c`, brightnessctl's udev rule, `services.autorandr` (default target `horizontal`,
started through `dwm-autorandr`), `programs.dconf`, `programs.thunar`, `qt.platformTheme = "qt5ct"`, fonts, the
`picom` and `clipmenud` user units, and `/etc/lunaris/nixos.conf` (what `install.sh`, `lunaris-update` and
`dwm-keyboard` read).

The module refuses to evaluate (assertions) when `unfreeApps` is on without unfree packages allowed, and when
`services.xserver.windowManager.dwm` is enabled too (two "dwm" sessions).

## What install.sh does on NixOS

1. **Keyboard profile** — `~/.config/dwm-btw.conf`; without a saved profile and without `--keyboard` it takes
   `programs.lunaris.keyboard` / `layouts` from `/etc/lunaris/nixos.conf`.
2. **Packages** — nothing. It says whether the module is enabled, and prints the snippet when it isn't (or when your
   options differ from it).
3. **Configs** — exactly as on Arch: every path of `manifest.txt` → `$HOME` (backups of files that differ),
   `lunaris.conf`, Thunar for folders, kitty as terminal, the weekly update timer.
4. **dwm + scripts** — no build: links `~/.local/bin/<command>` → `/run/current-system/sw/bin/<command>` for every
   Lunaris command (not `dwm` itself). The configs reach them by that path on every distro (dunst's
   `script = ~/.local/bin/dwm-notif`, `lunaris-update.service`, `~/.xinitrc`); the links follow `nixos-rebuild`.
   Copies the default wallpaper. Warns when your keyboard profile and the module's differ.
5. **System** — nothing; warns when you are not in the `video`, `i2c`, `networkmanager` groups. Dark GTK theme
   (`gsettings`).
6. **Microphone** — the RNNoise filter for your mic, with the plugin at
   `/run/current-system/sw/lib/ladspa/librnnoise_ladspa.so` (the module links it there, so it survives updates and
   garbage collection).

`sudo` is never used on NixOS. Re-running is safe.

## Packages: Arch → nixpkgs

| Arch (`packages/*.txt`) | nixpkgs / NixOS option |
|---|---|
| xorg-server | `services.xserver.enable` |
| xorg-xinit | `xinit` (and `services.xserver.displayManager.startx` with `sddm = false`) |
| xorg-xrandr, xorg-xsetroot, xorg-xprop, xorg-xrdb, xorg-xwininfo, xorg-xset (+ setxkbmap from the Gentoo list) | `xrandr`, `xsetroot`, `xprop`, `xrdb`, `xwininfo`, `xset`, `setxkbmap` |
| base-devel, libx11, libxft, libxinerama, fontconfig, freetype2, fribidi | not installed: dwm is built by Nix (`nix develop` in lunaris-dwm has them) |
| git, kitty, rofi, picom, dunst, libnotify, feh, xdg-utils, perl, xsettingsd, quickshell, fastfetch, htop | same names |
| python | `python3.withPackages (ps: [ ps.pillow ])` (dwm-wall draws per-screen wallpapers with Pillow) |
| pipewire, pipewire-pulse, pipewire-alsa, wireplumber | `services.pipewire` (`alsa`, `pulse`, `wireplumber`) + `security.rtkit` |
| pavucontrol | `pavucontrol`; **pactl**: `pulseaudio` (client tools only, the PulseAudio daemon stays off) |
| noise-suppression-for-voice | **`rnnoise-plugin`** |
| networkmanager | `networking.networkmanager.enable` |
| bluez, bluez-utils | `hardware.bluetooth.enable` (bluetoothctl included) |
| brightnessctl | `brightnessctl` + its udev rule (`services.udev.packages`) |
| ddcutil | `ddcutil` + `hardware.i2c.enable` |
| maim, xclip, xdotool, flameshot, clipmenu, i3lock, xcolor | same names (xcolor is packaged, no `cargo install` as on Gentoo) |
| autorandr | `services.autorandr` |
| sddm, qt6-5compat, qt6-svg | `services.displayManager.sddm` (Qt 6 greeter) + `kdePackages.qt5compat`, `qtsvg`, `qtvirtualkeyboard` |
| gnome-themes-extra, adw-gtk-theme, papirus-icon-theme | `gnome-themes-extra`, **`adw-gtk3`**, `papirus-icon-theme` |
| capitaine-cursors | `capitaine-cursors` (packaged, no download as on Gentoo) |
| qt5ct, qt6ct | `qt.platformTheme = "qt5ct"` (`libsForQt5.qt5ct` + `qt6Packages.qt6ct`) |
| ttf-jetbrains-mono, ttf-jetbrains-mono-nerd, ttf-go-nerd, ttf-dejavu, noto-fonts-emoji | `jetbrains-mono`, `nerd-fonts.jetbrains-mono`, `nerd-fonts.go-mono`, `dejavu_fonts`, **`noto-fonts-color-emoji`** |
| (Gentoo) ffmpeg, curl, unzip | same names, plus `file` (dwm-profile) and `glib` (gsettings) |
| (Gentoo) elogind, dbus | systemd (NixOS) |
| thunar | `programs.thunar.enable` |
| obs-studio | `obs-studio` |
| obsidian | `obsidian` (**unfree**) |
| brave-bin (AUR) | `brave` |
| visual-studio-code-bin (AUR) | `vscode` (**unfree**) |
| proton-mail-bin (AUR) | **`protonmail-desktop`** |
| vazirmatn-fonts (AUR) | `vazirmatn` (with `apps`) |

Nothing is missing from nixpkgs: the three things Gentoo downloads itself (capitaine-cursors, Vazirmatn, xcolor)
are packaged. Different names are in bold.

## Login screen: SDDM + Sugar Candy

The theme (`sddm/sugar-candy-dwm`, Qt 6) is the package `sddm-sugar-candy-dwm` of this flake; the module points
`services.displayManager.sddm.theme` at it and adds Qt5Compat, QtSvg and QtVirtualKeyboard to the greeter.
`10-dwm-btw.conf` becomes `services.displayManager.sddm.settings` (cursor, font, no on-screen keyboard, remember the
user and session). The login screen's keyboard layouts are the X server's (`services.xserver.xkb.layout`), so there
is no `Xsetup-dwm-btw` script. The **dwm** session (default) runs `dwm-session` = your `~/.xinitrc`.

```sh
sddm-greeter-qt6 --test-mode --theme /run/current-system/sw/share/sddm/themes/sugar-candy-dwm   # preview
sudo systemctl restart display-manager                                                        # restart it
journalctl -b -u display-manager                                                              # why it failed
```

A different login wallpaper: replace `sddm/sugar-candy-dwm/Backgrounds/wallpaper.jpg` in your fork, or override
the package. This needs `lunaris` in your module arguments: pass it with
`nixpkgs.lib.nixosSystem { specialArgs = { inherit lunaris; }; … }` and add it to the module header
(`{ lib, pkgs, lunaris, ... }:`).

```nix
services.displayManager.sddm.theme = lib.mkForce "${pkgs.runCommand "my-theme" { } ''
  cp -r ${lunaris.packages.${pkgs.stdenv.hostPlatform.system}.sddm-sugar-candy-dwm}/share/sddm/themes/sugar-candy-dwm $out
  chmod -R u+w $out && cp ${./wallpaper.jpg} $out/Backgrounds/wallpaper.jpg
''}";
```

## User guide

Everything in the main [README](README.md) applies (keys, workspaces, sidebar, bar, terminal). NixOS specifics:

### Switching the keyboard profile (AZERTY / QWERTY)
The workspace keys are compiled into dwm, and on NixOS dwm is part of the system:

```nix
programs.lunaris.keyboard = "qwerty";   # layouts follow (us,ir) unless you set programs.lunaris.layouts
```

then `sudo nixos-rebuild switch`, `dwm-keyboard set qwerty` (saves your profile: cheat sheet, layouts of the
session) and **Mod+Ctrl+Shift+q** (restart in place; the new dwm is picked up from `PATH`).
`dwm-keyboard set …` and the sidebar's *Settings → DWM → Keyboard* still save the profile and switch the layouts
right away; the rebuild step opens a terminal that tells you to set the option (there is no `sudo make install`).

### Hacking on dwm (user-local build)
Clone the source (another folder: `dwm-dev set-path`, or sidebar → DWM → Change folder):

```sh
git clone https://github.com/shahinabdi/lunaris-dwm ~/lunaris-dwm
```

`dwm-dev build` (Mod+a → DWM → Rebuild) then runs `nix build ~/lunaris-dwm#lunaris-dwm-<profile>`, links the result
as `~/.local/bin/dwm` (first in `PATH` in the Lunaris session) and restarts dwm in place. No sudo. New files must be
`git add`ed before Nix sees them. `rm ~/.local/bin/dwm` (and Mod+Ctrl+Shift+q) goes back to the system's dwm; keep
in mind a user-local dwm does not follow `nixos-rebuild`. `nix develop ~/lunaris-dwm` gives a shell where plain
`make` works.

### Updating
Two parts, like Gentoo's "system" and "Lunaris":

- **configs** (this repo, `~/lunaris`): sidebar → ⚙ Settings → **Updates**, or `lunaris-update apply` — pulls the
  repo and redeploys the configs that changed. A `~/lunaris-dwm` checkout is optional on NixOS; without one only
  `lunaris` is checked.
- **system** (dwm, scripts, packages, module): in your system flake

  ```sh
  nix flake update lunaris          # lunaris-dwm comes with it (pinned by lunaris' own flake.lock)
  sudo nixos-rebuild switch --flake .
  ```

  then Mod+Ctrl+Shift+q. `lunaris-update apply` reminds you of this at the end.

Keep both on the same version: the configs and the scripts are released together.

### Session services
`~/.xinitrc` starts picom and clipmenud with `lunaris-svc` → `systemctl --user` (as on Arch). PipeWire is socket
activated. Logs: `journalctl --user -u picom`. The units in `~/.config/systemd/user` (deployed by `install.sh`)
take precedence over the module's.

### Power, brightness, Wi-Fi, Bluetooth
As on Arch (`systemctl suspend`, brightnessctl, ddcutil, nmcli, bluetoothctl). Brightness keys need the `video`
group, external monitors the `i2c` group, Wi-Fi without a password prompt the `networkmanager` group: all three
come with `programs.lunaris.users`. Log out and in once after the first rebuild.

## Troubleshooting

**`Failed assertions: programs.lunaris.unfreeApps installs VS Code and Obsidian`** — add
`nixpkgs.config.allowUnfree = true;` (or an `allowUnfreePredicate` for `vscode` and `obsidian`), or
`programs.lunaris.unfreeApps = false;`.

**`programs.lunaris brings its own dwm`** — remove `services.xserver.windowManager.dwm.enable = true;`.

**Next to Plasma, GNOME or another desktop** — keep it; both sessions are listed on the login screen. Lunaris makes
**dwm** the default session and uses its own SDDM theme. To keep the other desktop as the default, set it
yourself, e.g. `services.displayManager.defaultSession = "plasma";`. With Plasma, Lunaris leaves `qt.platformTheme`
to Plasma (the dwm session still uses qt5ct). If you get `services.displayManager.defaultSession has conflicting
definition values` from Lunaris 0.12.0, update the flake (`nix flake update lunaris`) or set the default session as
above.

**`services.xserver.xkb.layout is set to "fr" in your configuration`** (warning) — the NixOS installer writes a
keyboard layout into `configuration.nix`. It wins, so the login screen uses it; the dwm session still switches to
`programs.lunaris.layouts`. Remove the `layout = …;` line (or set it to the same value) to silence the warning.

**`./install.sh` says the module is not enabled** — it looks for `/etc/lunaris/nixos.conf`, which only exists after
`nixos-rebuild switch` with `programs.lunaris.enable = true;`.

**Mod+1…0 / Mod+& é " … do the wrong thing** — `programs.lunaris.keyboard` and your profile disagree:
`dwm-keyboard` shows the profile, `cat /etc/lunaris/nixos.conf` what dwm was built with. Set the option, rebuild,
Mod+Ctrl+Shift+q. A leftover `~/.local/bin/dwm` (user-local build) wins over the system dwm: remove it.

**No noise-cancelling microphone** — `./install.sh --configs` after logging in (PipeWire must be running), then
`ls /run/current-system/sw/lib/ladspa/librnnoise_ladspa.so` and `systemctl --user restart pipewire`.

**No notifications in the sidebar list / `lunaris-update` timer fails** — the `~/.local/bin` links are missing:
`./install.sh --configs`.

**Profile picture not on the login screen** — `dwm-profile` copies it to `/usr/share/sddm/faces` with sudo on
Arch; on NixOS that folder is read-only. SDDM also reads `~/.face.icon` when the `sddm` user may:

```sh
ln -sf .face ~/.face.icon
setfacl -m u:sddm:x ~ && setfacl -m u:sddm:r ~/.face
```

**Sidebar (Mod+a) doesn't open** — `qs -c arch-sidebar` in a terminal shows the error.

**Wi-Fi asks for a password / brightness keys do nothing** — `programs.lunaris.users`, rebuild, log out and in.

**`fastfetch` / picom unit point to `/usr/bin`** — configs from before 0.12.0; `./install.sh --configs` updates them.

## Uninstall / go back

- `programs.lunaris.enable = false;` (or remove the module) and `sudo nixos-rebuild switch`
- your configs stay in `$HOME`; the previous versions are next to them as `*.bak-<date>`
- the links: `find ~/.local/bin -lname '/run/current-system/sw/bin/*' -delete`, and `~/.local/bin/dwm` if you made
  a user-local build

## For maintainers: what was changed for NixOS

**lunaris** (this repo)

| File | Change |
|---|---|
| `flake.nix` | `nixosModules.default`, packages (`sddm-sugar-candy-dwm`, `lunaris-session`, `dwm-autorandr`, lunaris-dwm), `nixosConfigurations.example`, checks (packages + evaluation of two example systems) |
| `nix/module.nix` | the `programs.lunaris` module |
| `nix/packages.nix` | the theme, the session (`dwm-session` + `dwm.desktop`) and `dwm-autorandr` as packages |
| `nix/example.nix` | the example machine of the checks |
| `install.sh` | detects NixOS; per-user part only (no sudo), `~/.local/bin` links to the system profile, RNNoise plugin path, module snippet. The Arch and Gentoo paths are unchanged (same `--dry-run` output) |
| `home/.config/systemd/user/picom.service` | `ExecStart=/usr/bin/env picom …` (was `/usr/bin/picom`) |
| `home/.local/bin/fastfetch` | falls back to the `fastfetch` on `PATH` when `/usr/bin/fastfetch` doesn't exist |
| `home/.config/autorandr/postswitch` | NixOS profiles appended to its `PATH` |
| `home/.xinitrc` | `dwm-keyboard` from `PATH` when `~/.local/bin/dwm-keyboard` is missing |

**lunaris-dwm**

| File | Change |
|---|---|
| `flake.nix`, `flake.lock`, `nix/package.nix` | the `lunaris-dwm` package (`keyboard` argument, scripts + `xkb-group` in `$out/bin`, runtime dependencies appended to their `PATH`), `-azerty` / `-qwerty` variants, overlay, dev shell |
| `scripts/dwm-dev` | `build` on NixOS: user-local Nix build into `~/.local/bin/dwm`, or how to rebuild the system |
| `scripts/dwm-keyboard` | without a saved profile, the module's keyboard (`/etc/lunaris/nixos.conf`) |
| `scripts/lunaris-update` | NixOS: no dwm rebuild, the lunaris-dwm checkout is optional, says how to update the system flake |
| `scripts/dwm-lock`, `dwm-monitor`, `dwm-power` | other Lunaris commands from `PATH` when `~/.local/bin/<command>` doesn't exist |
| `scripts/dwm-profile` | no copy to `/usr/share/sddm/faces` on NixOS |
| `scripts/dwm-bright` | `doctor` mentions the NixOS options |

Checked on NixOS 26.11 with nixos-unstable (Dec 2026): `nix flake check` in both repos, `nix build .#lunaris-dwm`
(both keyboards), the example system evaluated and built (without apps), the SDDM greeter loading the theme
(`--test-mode`, offscreen), `install.sh` on NixOS with and without the module, `lunaris-update check` / `apply`
without a dwm checkout, `dwm-dev build` (user-local), and the Arch path of `install.sh --dry-run` compared with the
previous version.
