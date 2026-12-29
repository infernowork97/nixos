# My NixOS (experimental toy project)

NixOS configuration for `software-factory`, a headless HP Omen laptop at home that runs Claude Code agents driven from a phone. Installed and operated from an Ubuntu machine with Nix. Start at [docs/SOFTWARE-FACTORY.md](docs/SOFTWARE-FACTORY.md).

---

> [!WARNING]
> ## SECURITY DISCLAIMER & PERSONAL USE NOTICE
>
> **This repository is my personal, experimental NixOS and NixVim configuration. It is NOT intended for production use, public deployment, or adoption by others.**
>
> - **USE AT YOUR OWN RISK.** This configuration may contain security vulnerabilities, incomplete hardening, experimental settings, or unsafe defaults that are intentionally or unintentionally present for my own convenience during development.
> - **NO WARRANTY.** I make absolutely no guarantees about the correctness, safety, or stability of anything in this repository. Configurations may break your system, expose sensitive data, or behave in unexpected ways.
> - **NOT SECURITY-AUDITED.** SOPS secrets management, disk encryption settings, SSH configuration, and any other security-sensitive components have NOT been independently audited. Do not assume they are safe or correct.
> - **NOT MAINTAINED FOR OTHERS.** This repo evolves for my personal needs. Breaking changes, incomplete states, and half-finished experiments are normal and expected.
> - **DO NOT USE THIS ON PRODUCTION SYSTEMS.** This is a lab/experimentation environment. It is explicitly not designed to be reproducible, secure, or safe outside of my own machines.
>
> If you are looking for a well-maintained, production-safe NixOS configuration, please look elsewhere. See the [LICENSE](./LICENSE) for full liability disclaimers.

---

## Agent harness

The agent harness lives in [Ivy-Apps/kategory](https://github.com/Ivy-Apps/kategory),
upstream's repository. This repo consumes it as the pinned `kategory` flake input:
skills, hooks, the `state` kernel, the `chief` program and the Claude Code version
come from there. The box compiles it, since its binary cache is not trusted.

What this repo owns is the `factory` profile, the agents' policy, and the chief and
admin agents, all in `programs/software-factory/`. Only `/sync-fork`
(`.claude/skills/sync-fork/`) moves the pin, together with upstream's commits.

---

## Key Programs

**NixVim** - `programs/nvim/`  
Full Neovim config via NixVim. LSP client config lives in `programs/nvim/languages/`; language binaries are installed via `modules/home/languages/`. Supports Haskell, TypeScript, Elixir, Nix, D2, YAML, and MDC.

---

## Directory Structure

```
flake.nix           - outputs: devShells, nixosConfigurations, checks
hosts/
  software-factory/ - the box's identity, disk layout and size
lib/                - system builder helpers
modules/
  home/             - Home Manager modules (factory/ is the agent account)
  nixos/server/     - the server's system configuration
programs/
  nvim/             - NixVim Neovim config (core/, languages/)
  software-factory/ - factory-ctl, Remote Control launchers, ops scripts, the agents' policy and profile
shells/             - dev shells (factory-install for the operator machine)
docs/               - setup and operations guides
just/               - Justfile recipes
```

---

## Docs

| Doc | Purpose |
|-----|---------|
| [docs/SOFTWARE-FACTORY.md](docs/SOFTWARE-FACTORY.md) | Install, use and recover the box |
| [docs/SOPS.md](docs/SOPS.md) | Secrets management with SOPS + age |

---

## Common Commands

```shell
nix develop .#factory-install   # the operator shell
just check                      # lint + architecture + format + flake check
just factory-status             # the box's RAM, disk and sessions
just factory-deploy             # break-glass deploy of the working tree
just mutation-diff              # mutants no test kills since origin/main (advisory)
```
