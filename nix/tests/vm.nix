# NixOS VM test of the Lunaris module + the per-user part (install.sh) on NixOS.
#   nix build .#checks.x86_64-linux.vm -L      (screenshots in ./result/*.png)
# SDDM autologin into the "dwm" session, then install.sh as the user (must not use sudo), then a second login
# that runs the deployed ~/.xinitrc (picom, clipmenud, dunst, bar, sidebar, wallpaper).
{
  pkgs,
  module,
  repo,
}:
pkgs.testers.runNixOSTest {
  name = "lunaris";

  nodes.machine =
    { pkgs, ... }:
    {
      imports = [ module ];

      programs.lunaris = {
        enable = true;
        keyboard = "azerty";
        layouts = "fr,us"; # not the default: proves the option reaches X, nixos.conf and install.sh
        apps = false;
        unfreeApps = false;
        users = [ "alice" ];
      };

      users.users.alice = {
        isNormalUser = true;
        uid = 1000;
        password = "foobar";
      };
      services.displayManager.autoLogin = {
        enable = true;
        user = "alice";
      };

      environment.systemPackages = [ pkgs.util-linux ]; # script(1): a tty for dwm-dev build

      virtualisation = {
        memorySize = 3072;
        cores = 4;
        # a sound card with a microphone, for the RNNoise part of install.sh
        qemu.options = [
          "-audiodev none,id=snd0"
          "-device intel-hda"
          "-device hda-duplex,audiodev=snd0"
        ];
      };
    };

  testScript = ''
    import shlex

    ENV = ("export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "
           "DISPLAY=:0; ")

    def xauth():
        pid = machine.succeed("pgrep -u alice -x dwm | head -1").strip()
        env = machine.succeed(f"tr '\\0' '\\n' < /proc/{pid}/environ")
        for l in env.splitlines():
            if l.startswith("XAUTHORITY="):
                return l
        return ""

    def user(cmd, check=True):
        full = ENV + f"export {xauth()}; " + cmd
        c = "su - alice -c " + shlex.quote(full)
        if check:
            return machine.succeed(c)
        return machine.execute(c)

    def soft(name, cmd):
        status, out = user(cmd, check=False)
        print(f"SOFT[{name}] status={status}\n{out}")
        return status, out

    start_all()

    with subtest("system: display manager, X, dwm as alice"):
        machine.wait_for_unit("display-manager.service")
        machine.wait_for_x()
        machine.wait_until_succeeds("pgrep -u alice -x dwm", timeout=180)
        machine.succeed("ps -o user=,args= -C dwm | grep -q '^alice'")
        machine.sleep(5)
        machine.screenshot("1-dwm-before-install")

    with subtest("/etc/lunaris/nixos.conf"):
        conf = machine.succeed("cat /etc/lunaris/nixos.conf")
        print(conf)
        for kv in ["KEYBOARD=azerty", "LAYOUTS=fr,us", "APPS=0", "UNFREE_APPS=0", "SDDM=1",
                   "RNNOISE_PLUGIN=/run/current-system/sw/lib/ladspa/librnnoise_ladspa.so"]:
            assert kv in conf, kv
        pkg = [l for l in conf.splitlines() if l.startswith("DWM_PACKAGE=")][0].split("=", 1)[1]
        machine.succeed(f"test -x {pkg}/bin/dwm && test -x {pkg}/bin/xkb-group")
        machine.succeed(f"grep -qx azerty {pkg}/share/lunaris-dwm/keyboard")

    with subtest("X keyboard layouts"):
        q = user("setxkbmap -query")
        print(q)
        assert "fr,us" in q, q

    with subtest("services, groups, i2c, LADSPA"):
        machine.wait_for_unit("NetworkManager.service")
        machine.succeed("systemctl is-enabled bluetooth.service")  # no BT adapter in the VM: may not run
        machine.wait_until_succeeds("systemctl --user -M alice@ is-active pipewire.socket", timeout=60)
        machine.succeed("systemctl --user -M alice@ is-active wireplumber.service || systemctl --user -M alice@ start wireplumber.service")
        groups = machine.succeed("id -nG alice")
        for g in ["video", "i2c", "networkmanager"]:
            assert g in groups.split(), (g, groups)
        machine.succeed("grep -rqE 'i2c.*GROUP=\"i2c\"' /etc/udev/rules.d/")
        machine.succeed("lsmod | grep -q i2c_dev")
        print(machine.succeed("ls -l /dev/i2c-* 2>&1 || true"))
        machine.succeed("for d in /dev/i2c-*; do [ -e \"$d\" ] || continue; [ \"$(stat -c %G \"$d\")\" = i2c ]; done")
        machine.succeed("test -f /run/current-system/sw/lib/ladspa/librnnoise_ladspa.so")
        machine.succeed("systemctl cat autorandr.service | grep -q 'ExecStart=.*dwm-autorandr'")
        print(machine.succeed("systemctl --user -M alice@ cat picom.service clipmenud.service 2>&1 || true"))

    with subtest("dwm-keyboard and dwm-dev build without a checkout (no profile saved yet)"):
        assert user("dwm-keyboard get profile").strip() == "azerty"
        assert user("dwm-keyboard get layouts").strip() == "fr,us"
        status, out = user("echo | script -qec 'dwm-dev build' /dev/null", check=False)
        print(out)
        assert "dwm is installed by the Lunaris NixOS module" in out, out
        assert 'programs.lunaris.keyboard = "azerty"' in out, out

    with subtest("install.sh as alice, no sudo"):
        user("mkdir -p ~/fakebin && printf '#!/bin/sh\\necho \"$@\" >> /tmp/sudo-called\\nexit 1\\n' > ~/fakebin/sudo && chmod +x ~/fakebin/sudo")
        user("cp -r ${repo} ~/lunaris && chmod -R u+w ~/lunaris")
        out = user("cd ~/lunaris && PATH=~/fakebin:$PATH ./install.sh --dry-run 2>&1")
        print(out)
        assert "(nixos," in out, out
        user("test ! -e ~/.config/dwm-btw.conf")
        out = user("cd ~/lunaris && PATH=~/fakebin:$PATH ./install.sh 2>&1")
        print(out)
        machine.succeed("test ! -e /tmp/sudo-called")
        # every manifest path deployed
        user("cd ~/lunaris && grep -vE '^\\s*(#|$)' manifest.txt | while read -r p; do test -e ~/\"$p\" || { echo missing $p; exit 1; }; done")
        user("grep -qx KEYBOARD=azerty ~/.config/dwm-btw.conf && grep -qx LAYOUTS=fr,us ~/.config/dwm-btw.conf")
        user("grep -q '^LUNARIS_DIR=' ~/.config/lunaris.conf")
        # ~/.local/bin links -> system profile, dwm itself not linked
        for c in ["dwm-keyboard", "dwm-notif", "lunaris-update", "lunaris-svc", "xkb-group", "dwm-status"]:
            t = user(f"readlink ~/.local/bin/{c}").strip()
            assert t == f"/run/current-system/sw/bin/{c}", (c, t)
        user("test ! -e ~/.local/bin/dwm")
        user("test ! -L ~/.local/bin/.dwm-keyboard-wrapped")
        user("test -f ~/Pictures/Wallpapers/mountain-lake.jpg")
        user("systemctl --user is-enabled lunaris-update.timer")
        # RNNoise
        user("grep -q /run/current-system/sw/lib/ladspa/librnnoise_ladspa.so ~/.config/pipewire/pipewire.conf.d/99-input-denoising.conf")
        machine.wait_until_succeeds("su - alice -c " + shlex.quote(ENV + "pactl list sources short | grep -q rnnoise_source"), timeout=60)
        # re-running is a no-op apart from messages
        out = user("cd ~/lunaris && PATH=~/fakebin:$PATH ./install.sh --configs 2>&1")
        print(out)
        assert "backup:" not in out, out
        machine.succeed("test ! -e /tmp/sudo-called")

    with subtest("second login: the full session from ~/.xinitrc"):
        machine.succeed("systemctl restart display-manager")
        machine.sleep(5)
        machine.wait_until_succeeds("pgrep -u alice -x dwm", timeout=180)
        machine.wait_until_succeeds("pgrep -u alice dunst", timeout=60)  # nixpkgs dunst is wrapped: comm = .dunst-wrapped
        machine.wait_until_succeeds("pgrep -u alice -f dwm-status", timeout=60)
        machine.sleep(15)
        machine.screenshot("2-session-after-install")
        q = user("setxkbmap -query")
        assert "fr,us" in q, q
        soft("picom", "systemctl --user status picom --no-pager; journalctl --user -u picom --no-pager -n 20")
        soft("clipmenud", "systemctl --user status clipmenud --no-pager; journalctl --user -u clipmenud --no-pager -n 20")
        soft("qs", "pgrep -a qs || pgrep -a quickshell")
        print(machine.succeed("journalctl -b -u autorandr --no-pager | tail -n 20"))
        soft("dunst-path", "cat /proc/$(pgrep -u alice -x dwm)/environ | tr '\\0' '\\n' | grep ^PATH=")
        machine.succeed("su - alice -c " + shlex.quote(ENV + "systemctl --user is-active clipmenud"))
        machine.succeed("su - alice -c " + shlex.quote(ENV + "systemctl --user is-active picom"))
        machine.wait_until_succeeds("su - alice -c " + shlex.quote(ENV + f"export {xauth()}; xprop -root WM_NAME | grep -q '\\\\001'"), timeout=60)  # dwm-status wrote the bar
        # picom --backend glx on the VM's software GL (vsync fails) stops repainting the screen: without it
        # the screenshot shows the real bar (dwm-status) instead of the first frame picom drew
        user("systemctl --user stop picom")
        machine.sleep(5)
        machine.screenshot("3-session-without-picom")
  '';
}
