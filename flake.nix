{
  description = "Lunaris: dwm desktop with a Quickshell sidebar, SDDM Sugar Candy and Tokyo Night (NixOS module)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    lunaris-dwm = {
      url = "github:shahinabdi/lunaris-dwm";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      lunaris-dwm,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # programs.lunaris.* — see NIXOS.md
      nixosModules = {
        lunaris = import ./nix/module.nix { inherit lunaris-dwm; };
        default = self.nixosModules.lunaris;
      };

      packages = forAllSystems (
        pkgs:
        let
          own = pkgs.callPackage ./nix/packages.nix { };
        in
        {
          inherit (own) sddm-sugar-candy-dwm lunaris-session dwm-autorandr;
          inherit (lunaris-dwm.packages.${pkgs.stdenv.hostPlatform.system})
            lunaris-dwm
            lunaris-dwm-azerty
            lunaris-dwm-qwerty
            ;
        }
      );

      # a small machine using the module: nix eval .#nixosConfigurations.example.config.system.build.toplevel.drvPath
      nixosConfigurations.example = nixpkgs.lib.nixosSystem {
        modules = [
          self.nixosModules.default
          ./nix/example.nix
        ];
      };

      checks = forAllSystems (
        pkgs:
        let
          system = pkgs.stdenv.hostPlatform.system;
          example =
            keyboard: sddm:
            (nixpkgs.lib.nixosSystem {
              modules = [
                self.nixosModules.default
                ./nix/example.nix
                {
                  nixpkgs.hostPlatform = system;
                  programs.lunaris = { inherit keyboard sddm; };
                }
              ];
            }).config.system.build.toplevel;
          # evaluates the whole system (every derivation) without building it
          evalCheck =
            name: toplevel:
            pkgs.runCommand "lunaris-eval-${name}" { } ''
              echo ${builtins.unsafeDiscardStringContext toplevel.drvPath} > $out
            '';
        in
        {
          inherit (self.packages.${system}) sddm-sugar-candy-dwm lunaris-session dwm-autorandr;
          eval-azerty-sddm = evalCheck "azerty-sddm" (example "azerty" true);
          eval-qwerty-startx = evalCheck "qwerty-startx" (example "qwerty" false);
          # VM test (SDDM autologin, dwm, install.sh as the user): nix build .#checks.<system>.vm -L
          vm = import ./nix/tests/vm.nix {
            inherit pkgs;
            module = self.nixosModules.default;
            repo = self;
          };
        }
      );

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
