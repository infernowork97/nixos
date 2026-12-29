# NixOS Configuration

Mono-repo for the `software-factory` NixOS server (an HP Omen laptop at home) and its dev shells. Entry point: `flake.nix`.

## Directory Structure

```
flake.nix       - outputs: devShells, nixosConfigurations, checks
lib/            - system builder helpers (mkNixosServer, forAllSystems)
adapters/       - bind flake inputs to host-agnostic programs (kategory.nix, software-factory.nix)
hosts/          - per-host identity (hostname, user)
modules/*.nix   - modules every system imports (e.g. nix.nix, home-manager.nix, theme.nix, secrets.nix)
modules/nixos/  - NixOS system configuration (server/ - software-factory)
modules/home/   - Home Manager modules (factory/ is the agent account's profile)
programs/       - reusable, host-agnostic program configs
programs/software-factory/ - factory-ctl, the Remote Control launchers, the ops scripts, the agents' policy and profile
programs/tech-checks/ - the `lua-<kind>` checks; the shell and Python ones are kategory's
shells/         - dev shells (default for repo recipes, factory-install for the operator machine)
secrets/        - sops-encrypted: common.yaml (global) + hosts/<hostname>.yaml
deslop/         - the architecture rules `deslop check .` enforces, and their baseline
.claude/rules/  - path-scoped detail for agents: each file's `paths:` says when it loads
```
A rule loads only on a Read of a matching path: read code with Read, or Read its rule yourself.

## Reproducibility

**Config plus any prior state gives the same result on what Nix owns.
Everything else is untouched. Applying twice equals applying once.**

- Owned: Nix replaces it fully.
- Keyed: Nix sets only its keys in a file the tool also writes.
- Untouched: never written.

Effect scripts never branch on prior state or on run order. Details:
`.claude/rules/reproducibility.md`, loaded under `programs/` and `modules/`.

## Architecture

Imports flow one way: `flake.nix` -> `lib/` -> `modules/` and `shells/` ->
`adapters/` -> `programs/`. `just check` enforces it with
[Deslop](https://github.com/Ivy-Apps/deslop) against `deslop/rules/architecture.yaml`;
see `docs/adr/0008-deslop-enforces-the-architecture.md`.

### `programs/` - program logic lives here

Plain Nix functions (not NixOS/HM modules) returning an attrset of derivations
or plain Nix values, such as an agent profile. They know nothing of hosts,
users or activation, so home modules and dev shells reuse them.

### `modules/home/` - thin wiring into Home Manager

Each imports from `programs/` via the `root` special arg (the flake self) and wires
the derivations into HM options. Keep them minimal: logic belongs in `programs/`.

### `shells/` - dev shells

Import from `programs/` directly using `self`, composing the program configs home modules use.

### `hosts/` - identity only

Hostname and user only. All real configuration lives in `modules/`.

### `lib/` - system assembly

Compose inputs, modules and hosts into complete NixOS system configurations.
Only `flake.nix` imports `lib/`; everything else is handed what it needs.

### `adapters/` - flake inputs into programs

A program never sees `inputs`, so an adapter does the binding: it takes
`inputs`, picks the packages and `flake = false` sources a program needs, and
calls that program's `default.nix`. Nothing else - no logic, no other imports.
`modules/` and `shells/` import an adapter instead of the program when the
program needs a flake input.

## Adding a New Program

1. Create `programs/<name>/default.nix` as a plain function returning an attrset of derivations
   or plain Nix values.
2. Create `modules/home/<name>.nix` as a thin HM wrapper that imports it via `root`.
3. Register the HM module in `modules/home/factory/default.nix`.
4. Optionally import `programs/<name>` directly in any `shells/` that need it.

## Checks

**Run the narrowest rung that covers the edit; `just check` runs once, at the end.**
`nix flake check` evaluates the host: never iterate with it.

1. A `.claude/skills` edit: `nix build --no-link .#checks.x86_64-linux.skills`
   and `.#checks.x86_64-linux.typos`.
2. A `programs/<x>` edit: build that program's check - `shell-tests` for
   `programs/software-factory`, `shell-script-tests` for other `.bats` suites, every
   `nvim-*` and `just tech lua` for `programs/nvim`, `nvim-kotlin` plus
   a `software-factory` host eval for `programs/kotlin`, `typos` - as
   `nix build --no-link .#checks.x86_64-linux.<name>`.
3. A `modules/` or `hosts/` edit: evaluate the touched host only, with
   `nix eval --raw .#nixosConfigurations.software-factory.config.system.build.toplevel.drvPath`.
   An added, moved or re-pointed import: `nix develop -c just architecture`.
4. A `.github/` edit: `nix build --no-link .#checks.x86_64-linux.zizmor` and
   `just tech shell`.
5. A `.md` edit or a moved file: `just links`.
6. A script or recipe: `nix develop -c just tech <name>` (`shell`, `python`).
7. `nix develop -c just quick-check` before handing back mid-work: lint,
   architecture, format and every `checks` derivation for this system. On
   Linux that evaluates the factory (`software-factory-activation`).
8. `nix develop -c just check` once on the final state. Never after a
   docs-only edit or behind a chained build, lint or test.

## Dependency Updates

**`nixpkgs` tracks `nixos-26.05`. The only host is x86_64-linux.**

Details: `.claude/rules/dependency-updates.md`, loaded when touching the flake.

## Secrets

**`myConfig.secrets` is the only door to `sops.secrets`. Never write
`sops.secrets` by hand.**

**Paths only, never values.** `builtins.readFile` on a decrypted path bakes plaintext into the world-readable store.

Details: `.claude/rules/secrets.md`, loaded when touching secrets or modules that
declare them.

## Agent harness

**The agent harness lives in [Ivy-Apps/kategory](https://github.com/Ivy-Apps/kategory),
upstream's repository, consumed here as the pinned `inputs.kategory`. It cannot be
edited from here, and only `/sync-fork` moves the pin.**

Its rules, ADRs, vision and install docs live there too. Kategory's lock picks the
Claude Code version. The box compiles kategory: its binary cache is not trusted.
`adapters/kategory.nix` binds kategory's `lib` and every path of it nixos uses,
with the nixpkgs kategory pins. Only `homeModules` is read directly.

This repository owns the consumer side: the `factory` profile
(`programs/software-factory/profile/`), the managed policy, chief's job and guide,
and the admin agent.
Two places pass it to kategory's `lib.claude-code` as `profiles`:
`modules/home/factory/claude-factory.nix` and the shell checks in `flake.nix`.

## Software factory

**A software factory is a headless server whose agents are driven from a phone
via Claude Code Remote Control. Its configuration must never change another
host.**

Details: `.claude/rules/software-factory.md`, loaded under
`programs/software-factory`, `modules/nixos/server` and `modules/home/factory`.
This repository is public: no IP addresses, tailnet names or private repository
names, ever.
Upstream ILIYANGERMANOV/nixos comes in through `/sync-fork` as merge
commits: only the owner merges that PR, in the browser, never squashed.
Chief never starts a deploy or a restart and has no autonomous mode.

## Neovim

Neovim, LSP and picker rules live in `programs/nvim/CLAUDE.md`. It loads for work
under `programs/nvim`; read it before editing `modules/home/languages/`.
