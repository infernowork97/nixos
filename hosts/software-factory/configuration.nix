{ lib, ... }:
{
  imports = [ ./disk-config.nix ];

  networking.hostName = "software-factory";

  # Whose GitHub approval `chief merge` asks for: one login. In /etc, so root
  # owns it and no agent can change it.
  environment.etc."kategory/approver".text = "infernowork97\n";

  myConfig = {
    # The agent account commits as a bot with write access only. main is guarded
    # by a ruleset (pull request required, no force pushes, no deletion), and a
    # merge into it needs infernowork97's approval on GitHub.
    user = {
      name = "factory";
      fullName = "infernal-software-factory";
      email = "375128574+infernal-software-factory@users.noreply.github.com";
    };

    # The operator machine's key.
    admin.authorizedKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhYu/b/3+boevsZiit1clWpwborD4noSkkbOQvBTBg1 operator"
    ];

    factory = {
      # HP Omen 15-ax005 (4 cores / 8 threads, 12 GB).
      size = "medium";
      label = "factory-omen";

      # Deploys are pulled from this repository (modules/nixos/server/ops.nix).
      deploy.repo = "infernowork97/nixos";

      # Public repositories only - private ones are added on the box with
      # `factory-ctl start` and never named here.
      repos = {
        nixos = "git@github.com:infernowork97/nixos.git";
        Designer = "git@github.com:infernowork97/Designer.git";
      };
    };

    secrets = {
      gh-token = { };

      # modules/secrets.nix declares this probe as global on every host. This
      # host's age key is not a recipient of secrets/common.yaml, so the probe
      # reads the same key from the host's own file instead.
      example-global.scope = lib.mkForce "host";
    };
  };

  system.stateVersion = "26.05";
}
