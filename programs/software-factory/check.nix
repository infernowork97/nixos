# checks.shell-tests: the factory's policy, scripts and admin skills, exercised
# without a server by the bats suites beside them (`ctl/disk.bats` tests
# `ctl/disk.sh`, `test_helper.bash` is what they share). git, process lookup and
# the filesystem are real: repositories are cloned from a local bare repository,
# and sessions are real processes. What cannot run in the build sandbox is a
# double - an in-memory systemd, GitHub's API and CLI, Nix's build and profile
# commands, Tailscale - and each records how it was called.
# On Linux the egress rules also go through `nft --check`, the same validation
# NixOS runs when it builds the host.
# Takes default.nix's arguments, and names only those it uses itself.
{
  pkgs,
  lib ? pkgs.lib,
  mkSkillsCheck,
  ...
}@args:

let
  factory = import ./. args;

  policy = factory.managedSettingsValue;
  mainPushDeny = [
    "Bash(git push * main)"
    "Bash(git push * main:**)"
    "Bash(git push * *:main)"
  ];
  # How the two carve-outs end that would otherwise forbid chief's job.
  chiefCarveOuts = [
    "the harness put to the user (`state answer`)"
    "by any route but `harness-dry-run` or `claude-relay`"
  ];
  # Chief's job grants first, then says what it never covers.
  chiefJobParts = lib.splitString "It never covers" factory.chief.job;
  chiefGrants = lib.head chiefJobParts;
  chiefLimits = lib.concatStrings (lib.tail chiefJobParts);
  # Only the owner starts these.
  ownerOnly = [
    "`chief admin`"
    "autonomous mode"
    "restart"
    "rollback"
  ];
  # How a guide would tell chief to give such an order.
  chiefOrders = [
    "chief admin --"
    "\"/deploy"
    "autonomous mode is on"
    "--force is ordered"
  ];
  policyAssertions = [
    {
      ok = policy.forceLoginMethod == "claudeai";
      msg = "forceLoginMethod must be claudeai, or an API key could bill the API";
    }
    {
      ok = policy.allowedProviders == [ "anthropic" ];
      msg = "allowedProviders must be exactly [ anthropic ]";
    }
    {
      ok =
        policy.disableClaudeAiConnectors && lib.elem "mcp__claude-code-remote__*" policy.permissions.deny;
      msg = "claude.ai connectors and the claude-code-remote server must be off, or a session can act on GitHub as the owner";
    }
    {
      ok = policy.permissions.disableBypassPermissionsMode == "disable";
      msg = "bypassPermissions must be disabled";
    }
    {
      ok = policy.permissions.defaultMode == "auto";
      msg = "sessions must start in auto mode";
    }
    {
      ok = !lib.any (lib.hasPrefix "Bash(gh pr merge") policy.permissions.deny;
      msg = "gh pr merge must not be denied: agents may merge when the user asks and approved on GitHub";
    }
    {
      ok = policy.permissions.denyInsteadOfPrompting;
      msg = "denyInsteadOfPrompting must be set, or a session waits overnight on a prompt nobody answers";
    }
    {
      # Force pushes are allowed, so these alone keep `main` from the obvious
      # push.
      ok = lib.all (r: lib.elem r policy.permissions.deny) mainPushDeny;
      msg = "the deny rules must keep every push to main";
    }
    {
      # Claude Code reads a trailing `:*` as the legacy prefix form, where an
      # earlier `*` is literal, so such a rule never matches.
      ok =
        !lib.any (
          r: lib.hasSuffix ":*)" r && lib.hasInfix "*" (lib.removeSuffix ":*)" r)
        ) policy.permissions.deny;
      msg = "a deny rule mixes * with a trailing :*, so it never matches";
    }
    {
      ok = lib.all (lib.elem "$defaults") (lib.attrValues policy.autoMode);
      msg = "every autoMode list must keep \"$defaults\", or it drops the built-in rules";
    }
    {
      ok = lib.any (
        e: lib.hasPrefix "Chief: " e && lib.hasInfix factory.chief.job e
      ) policy.autoMode.allow;
      msg = "autoMode.allow must hold the Chief entry with chief's whole job";
    }
    {
      ok = lib.hasInfix factory.chief.job factory.chief.instructions.text;
      msg = "~/chief/CLAUDE.md must hold chief's whole job";
    }
    {
      ok = !lib.any (r: lib.hasInfix "chief" r || lib.hasInfix "factory-ctl" r) policy.permissions.allow;
      msg = "the managed allow list must hold no chief or factory-ctl rule, or every session on the box gets it";
    }
    {
      ok =
        builtins.fromJSON factory.chief.settings.text == {
          permissions = {
            allow = [
              "Bash(chief *)"
              "Bash(factory-ctl wait-deploy *)"
            ];
            deny = [
              "Bash(chief admin *)"
              "Bash(factory-ctl deploy *)"
              "Bash(factory-ctl rollback *)"
              "Bash(factory-ctl restart *)"
              "Bash(factory-ctl reboot *)"
              "Bash(factory-ctl poweroff *)"
            ];
          };
        };
      msg = "~/chief/.claude/settings.json must allow chief and factory-ctl wait-deploy alone, and deny chief admin and every factory-ctl command that deploys, restarts or powers off";
    }
    {
      ok = lib.all (power: !lib.hasInfix power chiefGrants) ownerOnly;
      msg = "chief's job must grant no deploy order, restart, rollback or autonomous mode";
    }
    {
      ok = lib.all (power: lib.hasInfix power chiefLimits) ownerOnly;
      msg = "chief's job must say it never covers `chief admin`, a restart, a rollback or an autonomous mode";
    }
    {
      ok = !lib.any (order: lib.hasInfix order (builtins.readFile ./chief/guide.md)) chiefOrders;
      msg = "chief's guide must hold no order of a deploy or a restart";
    }
    {
      ok =
        lib.hasInfix "always needs a new approval" chiefGrants
        && lib.hasInfix "a commit newer than that approval" chiefLimits
        && !lib.hasInfix "--judged" factory.chief.instructions.text;
      msg = "chief must merge no commit newer than the owner's approval";
    }
    {
      ok =
        lib.hasInfix "a pull request from a `sync-upstream-*` branch" chiefLimits
        && lib.any (
          e:
          lib.hasPrefix "Reviewed Merge: " e
          && lib.hasInfix "It never covers a pull request from a `sync-upstream-*` branch" e
        ) policy.autoMode.allow;
      msg = "only the owner merges an upstream sync: chief's job and the Reviewed Merge entry must both say so";
    }
    {
      # An entry that words a carve-out without the exception blocks chief's job.
      ok = lib.all (
        carveOut:
        let
          pieces = lib.splitString carveOut (lib.concatLines policy.autoMode.allow);
        in
        lib.length pieces > 1 && lib.all (lib.hasPrefix ", outside the Chief entry") (lib.tail pieces)
      ) chiefCarveOuts;
      msg = "every carve-out that names `state answer` or the real login must end with \", outside the Chief entry\"";
    }
  ];
  failedPolicy = lib.filter (a: !a.ok) policyAssertions;

  work = "/tmp/factory-check";
  gcrootsAuto = "${work}/gcroots/auto";
  tmpDir = "${work}/tmp";

  # The flavor wrapper. LOCKED says whether its caller holds the factory's lock,
  # and it fails when ${work}/claude-fails exists.
  fakeClaude = pkgs.writeShellScriptBin "claude-factory" ''
    locked=yes
    ! ${lib.getExe pkgs.flock} --nonblock "$HOME/.claude/.factory.lock" true || locked=no
    echo "claude-factory $* LOCKED=$locked" >>"$CALLS"
    [ ! -e "$work/claude-fails" ]
  '';
  fakeClaudeUnwrapped = pkgs.writeShellScriptBin "claude" ''
    echo "claude $* GH_TOKEN=$GH_TOKEN PWD=$PWD" >>"$CALLS"
  '';

  remoteControl = factory.mkRemoteControl {
    claude = fakeClaude;
    claudeUnwrapped = fakeClaudeUnwrapped;
    ghToken = "${work}/gh-token";
    label = "factory-test";
    lockSeconds = 1;
  };

  applySetup = factory.mkApplySetup {
    claude = fakeClaude;
    # Long enough that a busy machine still frees the lock within the wait.
    lockSeconds = 5;
  };

  ctl = factory.mkCtl {
    opsStateDir = "${work}/ops";
    deployRepo = "owner/nixos";
    deployWorkflow = "deploy-factory.yml";
    deployHost = "factory-under-test";
    profile = "${work}/profiles/system";
    currentSystem = "${work}/current-system";
    waitAttempts = 4;
    waitSeconds = 0;
    inherit gcrootsAuto tmpDir;
  };

  boot = factory.mkBoot ctl {
    declared = "file://${work}/origin.git";
    unreachable = "file://${work}/missing.git";
  };

  deploy = factory.mkDeploy {
    repo = "owner/nixos";
    host = "software-factory";
    environment = "software-factory";
    tokenFile = "${work}/deploy-token";
    stateDir = "${work}/ops";
    profile = "${work}/profiles/system";
    currentSystem = "${work}/current-system";
    healthAttempts = 2;
  };

  maintenance = factory.mkMaintenance {
    stateDir = "${work}/ops";
    profile = "${work}/profiles/system";
    inherit gcrootsAuto tmpDir;
    # $HOME is ${work}/home.
    homesDir = work;
    uptimeFile = "${work}/uptime";
    setpriv = lib.getExe fakeSetpriv;
  };

  crashLog = factory.mkCrashLog {
    stateDir = "${work}/ops";
    pstoreDir = "${work}/pstore";
  };

  gcOnPressure = factory.mkGcOnPressure { gcBelowFreePercent = 10; };

  # An in-memory systemd: a unit is active while a file named after it exists.
  # Answers `is-active --quiet` for the deploy's health gate from $SSHD_UP, and
  # `show -p MainPID --value` from what the matching unit files hold, and
  # `list-units` with the files matching its patterns.
  fakeSystemctl = pkgs.writeShellScriptBin "systemctl" (builtins.readFile ./fakes/systemctl.sh);

  # Prints a fixed table, as `systemd-cgtop -b` does.
  fakeCgtop = pkgs.writeShellScriptBin "systemd-cgtop" (builtins.readFile ./fakes/systemd-cgtop.sh);

  # The real one: escaping is pure string work.
  systemdEscape = pkgs.writeShellScriptBin "systemd-escape" ''
    exec ${pkgs.systemd}/bin/systemd-escape "$@"
  '';

  # GitHub's CLI, for `resolve`, `deploy` and `wait-deploy`. Repositories come from
  # $GH/user-repos.json; a dispatched workflow run gets id 42, and it fails
  # when $GH/run-fails exists. Deployments come from the files fakeCurl reads,
  # and asking for them fails when $GH/github-down exists. Each time they are
  # asked for, the next line of $GH/steps runs, so a test can change the world
  # between two looks.
  fakeGh = pkgs.writeShellScriptBin "gh" (builtins.readFile ./fakes/gh.sh);

  # GitHub's REST API for the deploy script. GETs are answered from files in
  # $GH named after the endpoint; POST bodies are appended to $GH/posted. The
  # curl config arrives on stdin and is kept in $GH/config, apart from argv.
  fakeCurl = pkgs.writeShellScriptBin "curl" (builtins.readFile ./fakes/curl.sh);

  fakeNix = pkgs.writeShellScriptBin "nix" (builtins.readFile ./fakes/nix.sh);

  # The sandbox cannot change user, so this names the account it would become;
  # anything it runs is recorded and then behaves as that account.
  fakeSetpriv = pkgs.writeShellScriptBin "setpriv" (builtins.readFile ./fakes/setpriv.sh);

  # Profiles are symlinks in ${work}/profiles, as Nix keeps them. Nix opens
  # <profile>.lock, following a symlink there; with root's rights the write lands
  # wherever it leads, while a dropped account's reaches only what it owns.
  fakeNixEnv = pkgs.writeShellScriptBin "nix-env" (builtins.readFile ./fakes/nix-env.sh);

  fakeNixStore = pkgs.writeShellScriptBin "nix-store" ''
    echo "nix-store $*" >>"$CALLS"
    [ "$2" != --print-dead ] || echo "$HOME/garbage"
    [ "$1" != --realise ] || ln -sfn "$4" "$3"
  '';

  fakeTailscale = pkgs.writeShellScriptBin "tailscale" ''
    echo '{"BackendState": "Running"}'
  '';

  suites = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./test_helper.bash
      (lib.fileset.fileFilter (file: file.hasExt "bats") ./.)
    ];
  };

  skillsCheck = mkSkillsCheck factory.admin.skills;

  nftCheck = ''
    echo "nft --check: egress rules"
    cat >ruleset.conf <<'EOF'
    table inet factory-egress {
    ${factory.mkEgressRules 1000}
    }
    EOF
    # The same invocation NixOS uses for networking.nftables.checkRuleset:
    # an in-process kernel (lkl), with /etc lookups redirected into the store.
    export NIX_REDIRECTS=/etc/protocols=${pkgs.iana-etc}/etc/protocols:/etc/services=${pkgs.iana-etc}/etc/services
    LD_PRELOAD="${pkgs.libredirect}/lib/libredirect.so ${pkgs.lklWithFirewall.lib}/lib/liblkl-hijack.so" \
      ${pkgs.nftables}/bin/nft --check --file ruleset.conf
  '';
in
assert lib.assertMsg (failedPolicy == [ ]) (
  "software-factory managed settings: " + lib.concatMapStringsSep "; " (a: a.msg) failedPolicy
);
pkgs.runCommand "shell-tests"
  {
    nativeBuildInputs = [
      pkgs.bats
      pkgs.git
      pkgs.jq
      pkgs.procps
      pkgs.flock
      remoteControl.repo
      remoteControl.admin
      remoteControl.chief
      applySetup
      ctl
      boot
      deploy
      maintenance
      crashLog
      gcOnPressure
      fakeSystemctl
      fakeCgtop
      systemdEscape
      fakeGh
      fakeCurl
      fakeNix
      fakeNixEnv
      fakeNixStore
      fakeTailscale
    ];
    inherit work;
    repoArgs = lib.escapeShellArgs factory.remoteControlArgs.repo;
    homeArgs = lib.escapeShellArgs factory.remoteControlArgs.home;
    adminSettings = factory.admin.settings;
  }
  ''
    set -euo pipefail
    # Admin skills: frontmatter, names and description length.
    echo "admin skills: ${skillsCheck}"

    # One at a time: the programs have $work baked in.
    bats --recursive --formatter tap ${suites}

    ${nftCheck}

    echo "shell-tests: all checks passed"
    touch "$out"
  ''
