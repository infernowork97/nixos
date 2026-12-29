---
paths:
  - "flake.nix"
  - "flake.lock"
  - "modules/nix.nix"
  - ".github/dependabot.yml"
  - ".github/workflows/**"
---

## Dependency Updates

**`nixpkgs` tracks `nixos-26.05`**, the branch Hydra advances only once its Linux binaries are in `cache.nixos.org`. The only host is x86_64-linux.

Dependabot splits nix inputs into `nixpkgs-core` and `ungrouped` (a catch-all matching everything else), so a nixpkgs rev that breaks the build does not also hold back the rest, and an input nobody classified still gets updates instead of silently freezing. `ungrouped` restates the other membership in `exclude-patterns` because dependabot has no group-reference syntax; keep them in step.

**Only `/sync-fork` moves `kategory`.** Dependabot ignores it, `/deploy` never bumps it, and a bare `nix flake update` is wrong here: name the inputs. Kategory's skills, hooks and permissions run with the agents' credentials, so its commits are reviewed like upstream's.

**Kategory's own lock picks the Claude Code version**, so moving the pin can move Claude Code. Kategory probes each version before it takes it. See `docs/adr/0011-kategory-owns-agent-versions.md`.

**Kategory builds with the nixpkgs its own lock pins**, not ours: its fixed-output hashes hold only for that one. `adapters/kategory.nix` binds it, so never pass our `pkgs` to kategory or add a `nixpkgs.follows`. After changing `kategory`'s `inputs` in `flake.nix`, relock with `nix flake lock --override-input kategory github:Ivy-Apps/kategory/<the locked rev>`: a plain `nix flake lock` resolves a dropped `follows` to the branch's newest commit, not kategory's pin.

**Kategory's binary cache is not trusted**, so the box compiles it. Never add its substituter or key, nor pass `--accept-flake-config`.

To hold back a bad Claude Code:

1. In `flake.nix`, add one line to `kategory`'s `inputs`: `llm-agents.url = "github:numtide/llm-agents.nix/<last good rev>";`. The rev is `.nodes["llm-agents"].locked.rev` of an older `flake.lock`.
2. Run `nix flake lock`. A bare `--override-input` does not hold.

To lift the hold, delete the line, then run `nix flake update kategory/llm-agents`. On the box, `factory-ctl rollback` is the fast way out.
