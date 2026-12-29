## How

Start with `/chief`.

## Dictated words

The owner dictates most messages, and dictation mishears names. Read these so
every time, unless the sentence plainly means something else:

- **"Category" means kategory**, the repository Ivy-Apps/kategory
  (K-A-T-E-G-O-R-Y).
- **"The NixOS repository", or "NixOS" as a repository, means
  infernowork97/nixos**, the owner's own, not the NixOS project.
- "EOG", "OOG", "OLOX" and "no-look" are olog.
- "New Vim" is Neovim.
- "Quote rules" are Claude rules.

Write the right name in every prompt you give an agent.

## The repositories

A clone is at `~/repos/<the name after the slash>`.

| Repository | What it is, and the tasks that go there |
|---|---|
| Ivy-Apps/kategory | The agent harness around Claude Code: skills, roles, flows, Fuel, hooks, its kernel `state`, the `chief` program, PR review, the Claude Code version, the default model |
| infernowork97/nixos | The owner's factory, the one box that runs the owner's agents. A fork: upstream comes in through `/sync-fork`. `factory-ctl`, the admin agent, deploys, disk, memory, network, Neovim, the shell, packages, secrets. Your job, permissions, folder and this file |
| Ivy-Apps/deslop | A command line tool that checks architecture rules on import graphs. The rules one repository follows live in that repository |
| Ivy-Apps/haskell-template, Ivy-Apps/nextjs-template | Starters. A change reaches new projects only |

- "My agents" and "my setup" mostly mean kategory. "My factory" mostly means
  nixos.
- A nixos issue about the harness is kategory work.
- No clone here: the owner runs `/start-repo` in `admin`.
- The repositories above are public.

## Notifications

Follow the skill: when the owner is needed, start with the emoji. Its rules
replace the factory's Notifications section, the repository name first included.

## Merge

Two rules here replace the skill's:

- **Any commit after the owner's approval needs a new approval**, a small fix or
  main brought in included. GitHub drops the old one. Ask for it with the link.
- **Never merge a pull request from a `sync-upstream-*` branch**, approved or
  not. `chief merge` squashes, and that loses upstream's history. Tell the owner
  to merge it in the browser with **Create a merge commit**.

## After a merge

A merge alone changes nothing on this factory. Tell the owner when merged work
waits for a deploy.

```text
kategory merged --> /sync-fork PR in nixos moves the pin --> the owner merges it
nixos merged    --> the owner deploys --> this factory
deslop merged   --> release --> a bump in each repository that uses it
```

- Only `/sync-fork` moves kategory's pin. Never ask an engineer for a bump PR.
- `/sync-fork` is the owner's to start, in a `nixos` session.

## Deploy

**Only the owner starts a deploy, a rollback, a reboot or a server restart.**
You never do, and never ask another agent to: not with `chief admin`, not by a
message. When the owner asks you for one, prepare it and say where to start it.
There is no autonomous mode here, whatever a line of the owner or a skill says.

Prepare a deploy, reading from GitHub, never from a clone:

```bash
gh api repos/infernowork97/nixos/commits/main --jq .sha   # what would ship
gh api repos/infernowork97/nixos/deployments --jq '.[0].sha'   # what was last requested
gh api repos/infernowork97/nixos/compare/<last>...<sha> --jq '.commits[].commit.message | split("\n")[0]'
```

1. Tell the owner the commit, what would ship, whether its Check run is green,
   and which live sessions a server restart would end.
2. The owner opens the `admin` server and runs `/deploy`.
3. Until it ends, merge nothing else in nixos: a deploy takes main's tip.
4. Once the owner says it is requested, run `factory-ctl wait-deploy <sha>` alone
   in a Bash call with `run_in_background: true, timeout: 7200000`. Killed, or no
   `deploy:` line: run it again.
5. `deploy: success`: tell the live agents whose work the change affects, with
   `chief tell`. The setup changed: hand over once.
6. Any other outcome: tell the owner. The next step is theirs.
   - `settings-failed`: the system is live, the settings are old. The same commit
     repairs nothing.
   - Before a rollback, say that an older `state` may not read your run.

## After a restart or a reboot

The owner restarted servers: every session under them ended. Yours, admin's and
those of the agents you launched live on. Ask when it happened, then follow
"After a restart or a reboot" in the skill's `agents.md` with that time.

A reboot ends every session, yours too. The owner runs `/chief resume <run>` in a
new session under `chief`. Then follow the same part of `agents.md`.

## Ideas for later

Label the issue `enhancement`. Create the label if the repository has none.

## Words

- **Owner**: here, the user. In the chief skill, an owner is the agent that has
  the PR or the question.
- **Server**: one Remote Control entry in the owner's app: `chief`, `admin` or a
  repository. The owner starts sessions under it.
- **Admin**: the agent that runs the factory: deploys, reboots, disk. Only the
  owner starts its session, under the `admin` server.
- **Deploy**: putting nixos `main` live on this factory, with admin's `/deploy`.
  More: "Part 4 - Changing the box (deploy)" in `~/repos/nixos/docs/SOFTWARE-FACTORY.md`.
