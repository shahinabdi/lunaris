# Lunaris on NixOS: the system half of install.sh (packages, services, login screen, system files).
# The dotfiles (manifest.txt), the RNNoise microphone and the keyboard profile of your user stay with
# ./install.sh, exactly as on Arch and Gentoo (on NixOS it only does the per-user part). See NIXOS.md.
#
# Arch / Gentoo                                       here
#   packages/core.txt, gentoo/core.txt + guru.txt       environment.systemPackages, fonts.packages, services
#   packages/apps.txt + aur.txt (--no-apps, --no-aur)   apps, unfreeApps
#   make KEYBOARD=… && sudo make install (dwm)          keyboard, package (lunaris-dwm flake input)
#   localectl set-x11-keymap / 00-keyboard.conf         layouts -> services.xserver.xkb
#   SDDM + Sugar Candy (--no-sddm)                      sddm
#   30-touchpad.conf                                    services.libinput.touchpad
#   autorandr.service override + dwm-autorandr          services.autorandr + ExecStart override
#   60-lunaris-i2c.rules, i2c-dev, i2c group            hardware.i2c
#   systemctl enable NetworkManager, bluetooth, …       networking.networkmanager, hardware.bluetooth, services.pipewire
#   usermod -aG i2c (video)                             users
{ lunaris-dwm }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.lunaris;
  inherit (lib)
    mkEnableOption
    mkOption
    mkIf
    mkDefault
    mkForce
    types
    optionals
    literalExpression
    ;

  lunarisPkgs = pkgs.callPackage ./packages.nix { };
  b = x: if x then "1" else "0";

  unfreeAllowed =
    p:
    (pkgs.config.allowUnfree or false)
    || (pkgs.config ? allowUnfreePredicate && pkgs.config.allowUnfreePredicate p);
in
{
  options.programs.lunaris = {
    enable = mkEnableOption "the Lunaris desktop (dwm, Quickshell sidebar, SDDM Sugar Candy, Tokyo Night)";

    keyboard = mkOption {
      type = types.enum [
        "azerty"
        "qwerty"
      ];
      default = "azerty";
      description = ''
        Which keys the dwm workspace / screen shortcuts use (install.sh --keyboard).
        azerty: Mod + & é " ' ( - è _ ç à and Mod + ; / ,  ·  qwerty: Mod + 1 … 9 0 and Mod + . / ,
        It is compiled into dwm: changing it rebuilds dwm (nixos-rebuild, then Mod+Ctrl+Shift+q).
      '';
    };

    layouts = mkOption {
      type = types.strMatching "[a-z]+(\\([a-z0-9_-]+\\))?(,[a-z]+(\\([a-z0-9_-]+\\))?)*";
      default = if cfg.keyboard == "qwerty" then "us,ir" else "fr,ir";
      defaultText = literalExpression ''if keyboard == "qwerty" then "us,ir" else "fr,ir"'';
      example = "us,ir";
      description = "X keyboard layouts, comma separated; Mod+Space cycles through them (install.sh --layouts).";
    };

    apps = mkOption {
      type = types.bool;
      default = true;
      description = ''
        The workspace apps with a free licence: Thunar (4), Proton Mail (5), OBS Studio (10), Brave (2),
        and the Vazirmatn (Persian) font. false = install.sh --no-apps.
      '';
    };

    unfreeApps = mkOption {
      type = types.bool;
      default = cfg.apps;
      defaultText = literalExpression "config.programs.lunaris.apps";
      description = ''
        The workspace apps with an unfree licence: VS Code (3) and Obsidian (6). They need
        `nixpkgs.config.allowUnfree = true;` (or an `allowUnfreePredicate` that accepts vscode and obsidian).
      '';
    };

    sddm = mkOption {
      type = types.bool;
      default = true;
      description = ''
        The SDDM login screen with the Sugar Candy theme and a "dwm" session (= ~/.xinitrc).
        false = install.sh --no-sddm: log in on a TTY and run `startx`.
      '';
    };

    users = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [ "alice" ];
      description = ''
        Users added to the groups Lunaris needs: video (brightness keys), i2c (brightness of external
        monitors over DDC/CI) and networkmanager (Wi-Fi from the bar and the sidebar).
      '';
    };

    package = mkOption {
      type = types.package;
      default = (lunaris-dwm.overlays.default pkgs pkgs).lunaris-dwm.override { inherit (cfg) keyboard; };
      defaultText = literalExpression "lunaris-dwm (flake input) built with keyboard = config.programs.lunaris.keyboard";
      description = "The Lunaris dwm package (dwm + its helper scripts).";
    };
  };

  config = mkIf cfg.enable {
    # The installer's configuration.nix usually sets services.xserver.xkb.layout already: that value wins (only the
    # login screen uses it; the dwm session switches to programs.lunaris.layouts itself), but say so.
    warnings = lib.optional (config.services.xserver.xkb.layout != cfg.layouts) ''
      services.xserver.xkb.layout is set to "${config.services.xserver.xkb.layout}" in your configuration, so the login
      screen uses it instead of programs.lunaris.layouts ("${cfg.layouts}"). The dwm session still uses
      programs.lunaris.layouts. Remove your xkb.layout line (or set it to "${cfg.layouts}") to silence this.
    '';

    assertions = [
      {
        assertion = !cfg.unfreeApps || (unfreeAllowed pkgs.vscode && unfreeAllowed pkgs.obsidian);
        message = ''
          programs.lunaris.unfreeApps installs VS Code and Obsidian, which are unfree. Either allow them:
              nixpkgs.config.allowUnfree = true;
          (or a nixpkgs.config.allowUnfreePredicate accepting "vscode" and "obsidian"), or skip them:
              programs.lunaris.unfreeApps = false;
        '';
      }
      {
        assertion = !config.services.xserver.windowManager.dwm.enable;
        message = ''
          programs.lunaris brings its own dwm (lunaris-dwm): disable services.xserver.windowManager.dwm,
          otherwise the login screen lists two "dwm" sessions and the plain one is not Lunaris.
        '';
      }
    ];

    # ------------------------------------------------------------ X11, session, login screen
    services.xserver = {
      enable = true;
      xkb = {
        # 990: a layout already set in configuration.nix wins instead of conflicting (see the warning above)
        layout = lib.mkOverride 990 cfg.layouts;
        model = mkDefault "pc105";
      };
      # no SDDM: log in on a TTY and run startx (~/.xinitrc)
      displayManager.startx.enable = !cfg.sddm;
    };

    services.displayManager = {
      sessionPackages = [ lunarisPkgs.lunaris-session ];
      # 990: above the mkDefault of desktop modules (Plasma, GNOME… set their own session), below a plain user value
      defaultSession = mkIf cfg.sddm (lib.mkOverride 990 "dwm");
      sddm = mkIf cfg.sddm {
        enable = true;
        theme = "${lunarisPkgs.sddm-sugar-candy-dwm}/share/sddm/themes/sugar-candy-dwm";
        # the theme imports Qt5Compat.GraphicalEffects, QtQuick.VirtualKeyboard and SVG icons
        extraPackages = with pkgs.kdePackages; [
          qt5compat
          qtsvg
          qtvirtualkeyboard
        ];
        # system/etc/sddm.conf.d/10-dwm-btw.conf (the keyboard layouts come from services.xserver.xkb)
        settings = {
          Theme = {
            CursorTheme = "capitaine-cursors";
            CursorSize = 24;
            Font = "JetBrainsMono Nerd Font,11";
          };
          General.InputMethod = "";
          Users = {
            RememberLastUser = true;
            RememberLastSession = true;
          };
        };
      };
    };

    # touchpad: tap-to-click, natural scrolling (system/etc/X11/xorg.conf.d/30-touchpad.conf)
    services.libinput = {
      enable = true;
      touchpad = {
        tapping = true;
        tappingButtonMap = "lrm";
        naturalScrolling = true;
      };
    };

    # ------------------------------------------------------------ services
    networking.networkmanager.enable = mkDefault true;
    hardware.bluetooth.enable = mkDefault true;

    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
      wireplumber.enable = true;
    };
    security.rtkit.enable = mkDefault true;

    # brightness of external monitors (DDC/CI, dwm-bright): i2c-dev at boot, /dev/i2c-* for the i2c group
    hardware.i2c.enable = true;
    # brightness keys without root: the video group may write /sys/class/backlight
    services.udev.packages = [ pkgs.brightnessctl ];

    # monitors: plug in a screen -> saved layout, or extended side by side; screens asleep are left alone
    services.autorandr = {
      enable = true;
      defaultTarget = "horizontal";
    };
    systemd.services.autorandr.serviceConfig = {
      ExecStart = mkForce (lib.getExe lunarisPkgs.dwm-autorandr);
      TimeoutStartSec = "infinity"; # it may wait for the screens to wake up
    };

    # session services, started by ~/.xinitrc through lunaris-svc (same units as ~/.config/systemd/user;
    # files there, deployed by install.sh, take precedence over these)
    systemd.user.services.picom = mkIf (!config.services.picom.enable) {
      description = "picom compositor (Lunaris)";
      startLimitIntervalSec = 60;
      startLimitBurst = 5;
      serviceConfig = {
        ExecStart = "${pkgs.picom}/bin/picom --backend glx --vsync";
        Restart = "on-failure";
        RestartSec = 1;
      };
    };
    systemd.packages = [ pkgs.clipmenu ]; # clipmenud.service (not enabled: lunaris-svc starts it)
    systemd.user.services.clipmenud.environment = {
      CM_SELECTIONS = "clipboard"; # only Ctrl+C copies, not every mouse selection
      CM_MAX_CLIPS = "500";
    };

    programs.dconf.enable = true; # gsettings (dark GTK theme)
    programs.thunar.enable = mkIf cfg.apps true;

    # qt5ct + qt6ct, QT_QPA_PLATFORMTHEME=qt5ct like ~/.xinitrc. Not with Plasma: it would replace Plasma's own Qt
    # theme in the Plasma session too (the dwm session still gets qt5ct from ~/.xinitrc).
    qt = mkIf (!config.services.desktopManager.plasma6.enable) {
      enable = true;
      platformTheme = mkDefault "qt5ct";
    };

    users.groups = lib.genAttrs [ "video" "i2c" "networkmanager" ] (_: {
      members = cfg.users;
    });

    # ------------------------------------------------------------ packages
    environment.systemPackages =
      (with pkgs; [
        cfg.package # dwm + dwm-shot, dwm-clip, dwm-power, dwm-status, lunaris-update, …
        # X11
        xinit
        xrandr
        xsetroot
        xprop
        xrdb
        xwininfo
        xset
        setxkbmap
        git
        # desktop
        kitty
        rofi
        picom
        dunst
        libnotify
        feh
        xdg-utils
        perl
        xsettingsd
        quickshell
        fastfetch
        (python3.withPackages (ps: [ ps.pillow ])) # dwm-wall draws per-screen wallpapers with Pillow
        htop
        glib # gsettings
        # audio: PipeWire is a service; pactl (pulseaudio's client only) for the bar and install.sh
        pavucontrol
        pulseaudio
        rnnoise-plugin # noise-cancelling mic (~/.config/pipewire/pipewire.conf.d/99-input-denoising.conf)
        # brightness (laptop panel, external monitors)
        brightnessctl
        ddcutil
        # screenshots, clipboard, lock, colour picker
        maim
        xclip
        xdotool
        flameshot
        clipmenu
        i3lock
        xcolor
        # lock screen / profile picture (dwm-lock, dwm-profile), downloads (dwm-font)
        ffmpeg
        curl
        unzip
        file
        # look: GTK themes, icons, cursors (qt5ct / qt6ct come from qt.platformTheme, or below with Plasma)
        gnome-themes-extra
        adw-gtk3
        papirus-icon-theme
        capitaine-cursors
      ])
      ++ [ lunarisPkgs.lunaris-session ]
      # with Plasma, qt.platformTheme is left to Plasma: install qt5ct / qt6ct for the dwm session ourselves
      ++ optionals config.services.desktopManager.plasma6.enable [
        pkgs.libsForQt5.qt5ct
        pkgs.qt6Packages.qt6ct
      ]
      ++ optionals cfg.sddm [ lunarisPkgs.sddm-sugar-candy-dwm ]
      ++ optionals cfg.apps (
        with pkgs;
        [
          brave
          protonmail-desktop
          obs-studio
        ]
      )
      ++ optionals cfg.unfreeApps (
        with pkgs;
        [
          vscode
          obsidian
        ]
      );

    fonts.packages =
      (with pkgs; [
        jetbrains-mono
        nerd-fonts.jetbrains-mono
        nerd-fonts.go-mono
        dejavu_fonts
        noto-fonts-color-emoji
      ])
      ++ optionals cfg.apps [ pkgs.vazirmatn ];

    # the RNNoise LADSPA plugin at a path that survives updates: /run/current-system/sw/lib/ladspa
    environment.pathsToLink = [ "/lib/ladspa" ];

    # what the per-user part (install.sh, lunaris-update, dwm-keyboard) reads on NixOS
    environment.etc."lunaris/nixos.conf".text = ''
      # Lunaris NixOS module (programs.lunaris). Read by install.sh, lunaris-update and dwm-keyboard.
      KEYBOARD=${cfg.keyboard}
      LAYOUTS=${cfg.layouts}
      APPS=${b cfg.apps}
      UNFREE_APPS=${b cfg.unfreeApps}
      SDDM=${b cfg.sddm}
      DWM_PACKAGE=${cfg.package}
      RNNOISE_PLUGIN=/run/current-system/sw/lib/ladspa/librnnoise_ladspa.so
    '';
  };
}
