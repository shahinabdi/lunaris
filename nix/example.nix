# A minimal machine with Lunaris, used by the flake's checks and nixosConfigurations.example.
# Your own configuration only needs the programs.lunaris part (and nixpkgs.config.allowUnfree for the
# unfree apps), see NIXOS.md.
{ lib, ... }:
{
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  nixpkgs.config.allowUnfree = true; # VS Code, Obsidian (programs.lunaris.unfreeApps)

  programs.lunaris = {
    enable = true;
    keyboard = lib.mkDefault "azerty";
    users = [ "lunaris" ];
  };

  users.users.lunaris = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    initialPassword = "lunaris";
  };

  # just enough of a machine to evaluate
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  networking.hostName = "lunaris";
  system.stateVersion = "26.11";
}
