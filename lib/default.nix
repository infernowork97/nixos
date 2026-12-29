{ inputs, root }:
let
  inherit (inputs.nixpkgs) lib;

  # A headless NixOS server. Everything it needs lives in modules/nixos/server.
  # `platform` names the machine underneath, a key of `serverPlatforms`.
  mkNixosServer =
    hostname: system:
    { platform }:
    inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit inputs root; };
      modules = [
        inputs.disko.nixosModules.disko
        inputs.sops-nix.nixosModules.sops
        inputs.home-manager.nixosModules.home-manager
        "${root}/modules/theme.nix"
        "${root}/modules/nix.nix"
        "${root}/modules/home-manager.nix"
        "${root}/modules/secrets.nix"
        "${root}/modules/nixos/server"
        serverPlatforms.${platform}
        "${root}/hosts/${hostname}/configuration.nix"
      ];
    };

  # Each path is spelled out in full so `deslop` resolves the import.
  serverPlatforms = {
    omen = "${root}/modules/nixos/server/platforms/omen.nix";
  };

  forAllSystems =
    f:
    lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
      system:
      f (
        import inputs.nixpkgs {
          inherit system;
          config.allowUnfree = true;
        }
      )
    );
in
{
  inherit
    mkNixosServer
    forAllSystems
    ;
}
