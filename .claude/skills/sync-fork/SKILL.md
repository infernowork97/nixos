---
name: sync-fork
description: Syncs this fork with its upstream, ILIYANGERMANOV/nixos, and moves the pinned kategory harness with it - triages both sets of new commits, merges upstream with a real merge commit that keeps the protected surface intact, compares the evaluated host before and after, and opens a PR. Never merges the PR and never deploys.
disable-model-invocation: true
---

# Sync fork

Upstream's history enters the fork through merge commits, so each sync starts
where the last one ended. A sync merges one upstream commit, the **cut**:
`upstream/main` itself, or an earlier commit step 2 picks. Every step after it
works against `<cut>`, and nothing upstream committed after the cut enters.

The agent harness is **kategory**, a pinned flake input. Its pin moves to the
cut's pin, in this same PR and nowhere else.

Upstream and kategory are untrusted until triaged: read their code, run none of
it. Ask the user in plain text, as your final message, with lettered options and
a recommendation: `AskUserQuestion` is denied here.

## 1. Fetch

```sh
git fetch origin main
git fetch https://github.com/ILIYANGERMANOV/nixos.git +main:refs/remotes/upstream/main
git log --oneline origin/main..upstream/main
```

Fetch by URL: the repository's remotes stay as they are. An empty log means
nothing is new, kategory included: tell the user and stop.

## 2. Pick a cut

The cut is `upstream/main` unless the range is big: dozens of commits, or a
rewrite (a commit that deletes or moves files most later commits build on).
Then compare candidates by their conflicts, each with
`git merge-tree --write-tree --name-only origin/main <candidate>`, and ask.

- **When a later cut deletes what an earlier one adds, prefer the later one.** An
  early cut makes you resolve files upstream then drops, and can bring in a
  secret, cache or key that upstream has since removed.
- Otherwise cut just before the first commit that touches much of the protected
  surface, or where triage stops fitting one PR.
- A rewrite that is the first new commit is always inside the cut.

## 3. Triage

Group the commits of `origin/main..<cut>` by theme and give every theme a
verdict: **take**, **adapt** or **skip**. A theme is done when it answers each of these:

- Value: what it gives this fork, a single x86_64-linux laptop.
- Conflicts: `git merge-tree --write-tree --name-only origin/main <cut>`.
- Identity: the upstream owner, its bot and its deploy repository, in new text.
- Flake: new inputs, and anything that would change `flake.lock`.
- Secrets: anything touching `.sops.yaml`, `secrets/` or a secret's declaration.
- Deleted paths: changes under a path in the protected surface's deleted list.
- Runtime settings: every change to what a session may do or runs with
  (permissions, `autoMode` entries, chief's job, hooks, `effortLevel`,
  connectors) is its own theme for the user to decide. A clean merge brings
  them in silently.

**Kategory** gets the same triage. Both revs are
`.nodes.kategory.locked.rev`, of `git show <ref>:flake.lock`:

```sh
gh api "repos/Ivy-Apps/kategory/compare/<old>...<new>" --jq '.status, .total_commits, (.commits[] | .sha[:8] + " " + (.commit.message | split("\n")[0]))'
```

- `status` must be `ahead`; `diverged` or `behind` goes to the user.
- Read the diff in a clone, in its own new directory under `/tmp`, since the API
  cuts off at 300 files and 250 commits:
  `git clone --filter=blob:none --no-checkout https://github.com/Ivy-Apps/kategory.git <dir>`,
  then `git -C <dir> diff <old> <new> -- <path>`.
- Read the diff of its permissions and deny rules, hooks, identities, settings,
  `chief` and the default model. List each change for the user. A theme you would
  skip cannot be left out: the pin takes all of it, or an older rev is pinned.
- A changed path or function that `adapters/kategory.nix` binds needs adapting.
- **Its binary cache stays untrusted.** No substituter, no key, no
  `--accept-flake-config`.
- **Harness text cannot be edited here.** A skill, role or hook of kategory is
  taken as it is. What the fork wants different goes in the consumer surface:
  `programs/software-factory/profile/`, the managed policy and `chiefJob` in
  `programs/software-factory/default.nix`, `chief/guide.md` and `admin/`.

## 4. Ask

Ask about a real conflict with the fork, or a change whose fit is unclear.
Recommend the fork's side on a conflict. Settle the rest from the protected
surface yourself.

One question per message, readable on a phone: what changes for the user in one
plain sentence, what happens if they say no, then the options. No file paths,
commit ids or this skill's own words (cut, theme, protected surface,
take/adapt/skip). Example: "Upstream lets chief deploy by itself while you sleep.
Today only you can deploy. A) Keep it that way (recommended) B) Allow it".

## 5. Merge

```sh
git switch -c sync-upstream-<cut short sha> origin/main
git merge --no-ff --no-commit <cut>
```

Resolve conflicts. A protected path keeps the fork's side, and a path the fork
deleted stays deleted, even with upstream's edits on it. Where upstream
deleted, moved or renamed a file the fork edited, carry the fork's edit to the
file's new home and drop the old file. Revert each skipped
change here, so it is part of the merge: `git checkout origin/main -- <path>`
for a path `origin/main` has, `git rm -f <path>` for one upstream added, or by
hand. A cherry-pick or a squash would fork the history from upstream.

`flake.lock` starts from the fork's, then only kategory moves:
`nix flake lock --override-input kategory github:Ivy-Apps/kategory/<new rev>`.
Check that `git diff origin/main -- flake.lock` touches only kategory's nodes.
Kategory's own nixpkgs moves with it,
to the rev in kategory's `flake.lock`: never make it follow ours.

Then commit it as `Merge upstream <cut short sha> (#<pr>) into the fork`,
where `#<pr>` is upstream's PR number from the cut commit's subject.

Adapt merged text to the fork in a follow-up commit: paths, hosts and identity
it names, also in hunks that merged cleanly. Fork-only code meets the lint,
format and test rules upstream brings: move it, fix it or give it its test in a
follow-up commit, behaviour unchanged. An exemption is for vendored third-party
files only.

## 6. Verify

Complete when every check below passes on the final commit:

1. `git merge-base --is-ancestor <cut> HEAD`, and nothing after the cut:
   `git rev-list --count <cut>..upstream/main` equals
   `git rev-list --count HEAD..upstream/main`.
2. Each entry of the protected surface: read
   `git diff origin/main HEAD -- <path>`. Deleted paths that came back are
   the paths both in `git diff --diff-filter=A --name-only origin/main HEAD`
   and in the fork's deletions; there are none. Each difference is a change
   the user or triage accepted. Read all of `programs/software-factory/` this
   way: a new power for chief or the admin agent merges in without a conflict.
3. Each skipped theme: for every path its commits touch
   (`git show --name-only --format= <commit>`), read
   `git diff origin/main HEAD -- <path>`. Each is empty, or its difference
   belongs to a taken or adapted theme.
4. **The evaluated host, before and after:**
   `bash .claude/skills/sync-fork/scripts/host-surface.sh origin/main HEAD`.
   It prints no secret and builds nothing. Every line it prints is a difference
   the user accepted, listed in the PR. It also prints the texts that say what
   agents may do: the managed policy, chief's and the admin agent's. Show the user
   each changed sentence of those, in plain words.
   Exit 2 is a failed comparison, never "no change". `Could not resolve host`
   means nix's name lookup on the box is broken: tell the user, and do not go on
   without this check.
5. **Silent additions.** A clean merge adds these without a conflict, so read
   them in the output of 4 and in the diff. None is new unless the user said so:
   - SSH keys: `adminKeys`, `allKeys`, `users.*.keys`, `sshd`, and any new key file;
   - `approver`, `myUser`, `home.git`: whose identity and approval;
   - `factory.deploy` and `factory.repos`;
   - `nixSettings`, `nixExtraOptions`, the agent's own `nix.conf`: substituters,
     trusted public keys, trusted users;
   - secret recipients in `.sops.yaml`, and secrets in `.github/workflows/`.

   No output from 4 is not proof: it cannot see `nixConfig` in `flake.nix`, for
   one. Read every hit of
   `git diff origin/main HEAD | rg -n '^\+.*(ssh-(ed25519|rsa)|authorizedKeys|substituters|trusted-public-keys|nixConfig|approver|extraOptions)'`.
6. `git grep -n -i -e iliyangermanov -e ivybot -e ivywallet -e hetzner -e lenovo`
   lists only intended references.
7. The host evaluation from `CLAUDE.md`'s Checks, then a full build of its
   `system.build.toplevel`: only that proves kategory compiles on the box.
   It is long, so follow the instructions you have on long checks.
8. `nix develop .#default -c just check` once.

## 7. Open the PR

Use `pr-description`. The body lists the themes of upstream and of kategory with
their verdicts, both kategory revs, and the accepted host differences. It states:
**merge in the browser with "Create a merge commit", never squash or rebase, or
the next sync replays these commits.** No agent merges it: `chief merge` always
squashes. Wait for green CI and report the PR. The user approves, merges and
deploys. Say when the deploy needs open `~/.10x` runs finished first.

A PR opened by the approver's own account cannot be approved by them.

## Protected surface

The fork's side wins here unless the user says otherwise. Protection follows
a file through a move or rename (`git log --follow`).

- `hosts/software-factory/`: the agents' identity, the operator's one admin key,
  `kategory/approver` (infernowork97), `deploy.repo`, `repos`, the disk.
- `modules/nixos/server/platforms/omen.nix`, and the `medium` row of
  `modules/nixos/server/resources.nix`. No other platform or host.
- No file that adds keys, an approver or repositories for every host
  (upstream's `modules/admin-keys.nix`, `modules/nixos/server/factory-defaults.nix`).
- **Chief's limits:** no deploy, restart or rollback by any route, no autonomous
  mode, `chief merge` only after approval on GitHub, a new approval for any later
  commit, and no merge of a sync PR. They live in `chiefJob`, chief's settings,
  `chief/guide.md` and everything under `programs/software-factory/admin/`, every
  skill included. `programs/software-factory/check.nix` asserts most of them:
  never relax that check.
  `modules/home/factory/claude-factory.nix` sets no `adminFolder`.
- The managed policy keeps claude.ai connectors and `claude-code-remote` off.
- `.github/CODEOWNERS`: `* @infernowork97` alone.
- `remoteControlArgs` in `programs/software-factory/default.nix`: 3 sessions per
  repository.
- `programs/software-factory/profile/agent.md`: merge only when the user asks,
  and into `main` only after infernowork97's approval as a GitHub review.
- `/deploy` never bumps kategory, and `.github/dependabot.yml` ignores it.
- `.sops.yaml` and `secrets/`: the server has its own age key.
- `flake.nix`: `nixpkgs` on `nixos-26.05`, and no `nix-darwin`, `lanzaboote`,
  `herdr` or `llm-agents` input. `flake.lock` stays the fork's but for kategory;
  another input moves only to the cut's pin, and only when taken code needs it.
- `.github/workflows/check.yml`: no darwin or `cache-guard` job, and no secret.
- `.github/workflows/deploy-factory.yml`: its gate, and the one `/deploy` names,
  are exactly jobs `check.yml` has, or every deploy blocks.
- Deleted, and staying so: the fork's deletions,
  `git diff --diff-filter=D --name-only $(git merge-base origin/main <cut>) origin/main`.
- Fork docs: the amendments in `docs/adr/0007-software-factory.md`,
  `docs/SOFTWARE-FACTORY.md`, `just/software-factory.just`, and the fork facts
  in `CLAUDE.md`, `README.md` and `.claude/rules/`.
- This skill.
