---
name: deploy
description: Deploy the latest main of the nixos repository to this software factory server, or roll back to the previous system. Deploys run only for commits whose CI passed, roll back by themselves if the box stops being reachable, and restart the running repository servers so they get the new setup. Use when the person asks to deploy, update the server, or undo a deploy.
argument-hint: "[rollback | no restart, restart idle servers only]"
---

# Deploy or roll back

## Who ordered it

Only the person does, in this session. When the prompt says chief or another
agent sent it, start nothing: say that the person starts deploys and rollbacks
here, and stop.

## Deploy

1. Run `factory-ctl status`. If repositories have live sessions and step 4 ends
   them, say how many. Do not block on it.
2. Check CI on main's tip before deploying. Pass `--repo infernowork97/nixos`
   to every `gh run` command.
   - Get the sha with `gh api repos/infernowork97/nixos/commits/main --jq
     .sha`, then its Check run with `gh run list --workflow check.yml --commit
     <sha> --json databaseId,status,conclusion,url`.
   - The person named a commit and the tip is another one: report both and stop.
     `factory-ctl deploy` takes whatever the tip is.
   - Still running: run `gh run watch <id> --exit-status` in the background
     (`run_in_background`), with no sleep or polling loop, and go on when it
     ends.
   - Failed: list the failed jobs with `gh run view <id> --json jobs`. If
     any of them is `check` or `checks-x86_64`, report the failure with the
     run's link and stop. Otherwise deploy anyway: only those two jobs gate
     deploys (`.github/workflows/deploy-factory.yml`).
   - Passed: run `factory-ctl deploy`. It waits for the GitHub workflow,
     which refuses unless CI passed on main's tip. On failure it prints why
     and a link: report that and stop.
3. Write one line: `Deploy of <sha> requested.` Then run
   `factory-ctl wait-deploy <sha>` with `run_in_background: true, timeout:
   7200000`, and go on when it ends. Its last line is `deploy: <outcome> <url>`.
   Killed, or no such line: run it again.
   - `success`: go to step 4.
   - `settings-failed`: the system is live, but the agents' settings are old.
     Restart nothing, report it and stop.
   - Anything else: report the outcome with what `factory-ctl status` says of
     the last deploy, and stop.
4. Restart the repositories `factory-ctl status` shows as `on`, so each server
   runs the new skills and setup. The deploy itself restarts no server.
   - "Restart idle servers only": run `factory-ctl restart <name>` for each, never
     with `--force`. Exit 2 means live sessions: skip that server and report it.
     Never ask.
   - Otherwise: run `factory-ctl restart --force <name>` for each. The person said
     not to restart, or named some: do that instead.
   - Never restart the admin agent's server or chief's. They keep the old
     setup until a reboot, or until the person runs, on the operator machine,
     `ssh factory@software-factory systemctl --user restart claude-rc-admin claude-rc-chief`.
5. Report in one line: the full sha, each server restarted or skipped, and any
   session the restarts ended. On a second line say that chief's and admin's
   servers still run the old setup, with the command from step 4.

The deploy ships kategory at the revision `flake.lock` pins. Only `/sync-fork`
moves that pin: never bump it here.

## Roll back

On "rollback" or "undo the deploy": confirm once. Then run `factory-ctl rollback`
and check `factory-ctl status` for the result. On success, restart the servers as
in step 4 of Deploy. Only the previous generation is kept, so a second rollback
goes forward again.
