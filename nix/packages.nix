# Lunaris pieces that live in this repo, as Nix packages (used by the NixOS module in ./module.nix).
# The same files install.sh copies to /usr/share, /usr/local and /etc on Arch / Gentoo.
{
  lib,
  stdenvNoCC,
  runCommand,
  autorandr,
}:
let
  repo = ../.;
in
{
  # sddm/sugar-candy-dwm -> share/sddm/themes/sugar-candy-dwm (Qt 6 greeter; needs Qt5Compat + QtSvg)
  sddm-sugar-candy-dwm = stdenvNoCC.mkDerivation {
    pname = "sddm-sugar-candy-dwm";
    version = "1.6";
    src = repo + "/sddm/sugar-candy-dwm";
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/share/sddm/themes
      cp -r . $out/share/sddm/themes/sugar-candy-dwm
    '';
    meta = {
      description = "Sugar Candy SDDM theme, ported to Qt 6 with Tokyo Night colours (Lunaris)";
      license = lib.licenses.gpl3Plus;
      platforms = lib.platforms.linux;
    };
  };

  # the "dwm" session of the login screen = ~/.xinitrc (system/usr/local/bin/dwm-session + dwm.desktop)
  lunaris-session =
    runCommand "lunaris-session"
      {
        passthru.providedSessions = [ "dwm" ];
        meta = {
          description = "Lunaris X session for display managers (runs ~/.xinitrc)";
          platforms = lib.platforms.linux;
        };
      }
      ''
        install -Dm755 ${repo + "/system/usr/local/bin/dwm-session"} $out/bin/dwm-session
        install -Dm644 ${
          repo + "/system/usr/local/share/xsessions/dwm.desktop"
        } $out/share/xsessions/dwm.desktop
        substituteInPlace $out/share/xsessions/dwm.desktop \
          --replace-fail /usr/local/bin/dwm-session $out/bin/dwm-session
      '';

  # monitor hotplug: autorandr, but not while the screens are blanked (system/usr/local/bin/dwm-autorandr)
  dwm-autorandr = runCommand "dwm-autorandr" { meta.mainProgram = "dwm-autorandr"; } ''
    install -Dm755 ${repo + "/system/usr/local/bin/dwm-autorandr"} $out/bin/dwm-autorandr
    substituteInPlace $out/bin/dwm-autorandr \
      --replace-fail /usr/bin/autorandr ${autorandr}/bin/autorandr
    patchShebangs $out/bin
  '';
}
