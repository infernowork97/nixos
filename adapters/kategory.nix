# The one table of what nixos binds from kategory: its `lib`, and the helpers it
# reaches by path, so a rename in kategory is one edit here. Callers read only
# `homeModules` directly.
#
# Everything here builds with the nixpkgs kategory pins, never the host's:
# kategory's fixed-output hashes (qa-tools' pnpm deps) hold only for the tools of
# its own pin. The caller's `pkgs` only names the system. `legacyPackages` is
# evaluated once however many callers import this; it has no allowUnfree, and
# what kategory takes from it needs none.
{ inputs, pkgs }:
let
  k = inputs.kategory;
  kategoryPkgs = k.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  withPkgs = f: args: f (args // { pkgs = kategoryPkgs; });
in
{
  # `claude-code`, `agents`, `opencode` and `harness-dry-run`, called without
  # `pkgs`.
  lib = builtins.mapAttrs (_: withPkgs) k.lib;
  shellCheck = import "${k}/programs/shell-check" { pkgs = kategoryPkgs; };
  # The directory holding test_helper.bash, for BATS_LIB_PATH: a copy of it
  # alone, as kategory's own `../shell-check` literal gives its check.
  shellCheckDir = builtins.path {
    name = "shell-check";
    path = "${k}/programs/shell-check";
  };
  formatter = import "${k}/programs/tech-checks/formatter.nix" { pkgs = kategoryPkgs; };
  # The tech-check groups, functions of the repository root and the harness
  # pieces they run: see each file's arguments.
  shellChecks = withPkgs (import "${k}/programs/tech-checks/shell.nix");
  pythonChecks = withPkgs (import "${k}/programs/tech-checks/python.nix");
  # `{ src }`: zizmor over src's .github.
  zizmorCheck = withPkgs (import "${k}/programs/zizmor/check.nix");
  ghcidScript = builtins.path {
    name = "ghcid.sh";
    path = "${k}/programs/haskell/ghcid.sh";
  };
  playwright = import "${k}/programs/playwright" { pkgs = kategoryPkgs; };
  techTools = import "${k}/programs/tech-checks/tools.nix" { pkgs = kategoryPkgs; };
  vale = import "${k}/programs/agents/vale" { pkgs = kategoryPkgs; };
  keyedJsonUpdate = import "${k}/programs/keyed-json" { pkgs = kategoryPkgs; };
  typos = import "${k}/programs/typos" { pkgs = kategoryPkgs; };
  deny = import "${k}/programs/claude-code/deny.nix";
  # `builtins.path` copies this one file, as a `./trust.sh` literal would: a
  # plain "${k}/..." string would put all of kategory's source in the closure.
  trustScript = builtins.path {
    name = "trust.sh";
    path = "${k}/programs/claude-code/relay/trust.sh";
  };
}
