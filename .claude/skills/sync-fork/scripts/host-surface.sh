#!/usr/bin/env bash
# host-surface.sh <before ref> <after ref>
#
# Prints what a sync changes on the evaluated host: the before/after diff of
# host-surface.nix. Exit 0: nothing changed. Exit 1: it did. Exit 2: could not
# compare. It evaluates commits, never the working tree, and builds nothing.
set -euo pipefail

main() {
  [ "$#" -eq 2 ] || die "usage: host-surface.sh <before ref> <after ref>"
  local work
  work=$(mktemp -d)
  # shellcheck disable=SC2064 # $work is this function's: expand it now
  trap "rm -rf '$work'" EXIT
  surface "$1" >"$work/before"
  surface "$2" >"$work/after"
  diff -U 2 --label "$1" --label "$2" "$work/before" "$work/after" || {
    [ "$?" -eq 1 ] || die "diff failed"
    exit 1
  }
}

# The host surface of commit $1, as sorted JSON. A text of many lines becomes a
# list of them, so the diff shows the line that changed.
surface() {
  local rev common
  rev=$(git rev-parse --verify --quiet "$1^{commit}") || die "no such commit: $1"
  common=$(git rev-parse --path-format=absolute --git-common-dir)
  nix eval --quiet --json --no-accept-flake-config \
    "git+file://$common?rev=$rev#nixosConfigurations.software-factory.config" \
    --apply "$(<"$(dirname "${BASH_SOURCE[0]}")/host-surface.nix")" |
    jq -S 'walk(if type == "string" and contains("\n") then split("\n") else . end)' ||
    die "cannot evaluate $1"
}

die() {
  echo "ERROR: $1" >&2
  exit 2
}

main "$@"
