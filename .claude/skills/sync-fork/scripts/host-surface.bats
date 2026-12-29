#!/usr/bin/env bats
# shellcheck disable=SC2016 # a stub's body expands when the stub runs
# The comparison against a real git repository. Nix is a double: it answers for
# a commit with the surface.json that commit holds, and fails where it holds none.

bats_load_library test_helper.bash
bats_require_minimum_version 1.5.0

setup() {
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
  cd "$BATS_TEST_TMPDIR" || return
  git init --quiet repo
  cd repo || return
  git config user.name test
  git config user.email test@example.com
  stub nix 'for arg in "$@"; do
    case "$arg" in
      git+file://*) rev=${arg#*rev=}; git show "${rev%%#*}:surface.json" || exit 1 ;;
      *) ;;
    esac
  done'
}

# Commits $1 as the host's surface and tags it $2.
host() {
  printf '%s\n' "$1" >surface.json
  git add surface.json
  git commit --quiet --allow-empty -m "$2"
  git tag "$2"
}

compare() { bash "$BATS_TEST_DIRNAME/host-surface.sh" "$@"; }

@test "the same host in another key order is no change" {
  host '{"approver": "a", "keys": ["k1"]}' before
  host '{"keys": ["k1"], "approver": "a"}' after

  run --separate-stderr compare before after

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "a silently added key is shown" {
  host '{"keys": ["k1"]}' before
  host '{"keys": ["k1", "k2"]}' after

  run --separate-stderr compare before after

  [ "$status" -eq 1 ]
  [[ "$output" == *'+    "k2"'* ]]
}

@test "a key, a cache and a key file added together are each shown" {
  host '{
    "allKeys": ["ssh-ed25519 OWNER"],
    "nixExtraOptions": "keep-outputs = true\nwarn-dirty = false",
    "sshd": {"authorizedKeysFiles": ["%h/.ssh/authorized_keys"]}
  }' before
  host '{
    "allKeys": ["ssh-ed25519 OWNER", "ssh-ed25519 STRANGER"],
    "nixExtraOptions": "keep-outputs = true\nextra-substituters = https://cache.example\nwarn-dirty = false",
    "sshd": {"authorizedKeysFiles": ["%h/.ssh/authorized_keys", "/etc/more-keys"]}
  }' after

  run --separate-stderr compare before after

  [ "$status" -eq 1 ]
  [[ "$output" == *'+    "ssh-ed25519 STRANGER"'* ]]
  [[ "$output" == *'+    "extra-substituters = https://cache.example"'* ]]
  [[ "$output" == *'+      "/etc/more-keys"'* ]]
}

@test "a commit that does not evaluate is an error, never no change" {
  host '{"keys": []}' before
  git rm --quiet surface.json
  git commit --quiet -m broken
  git tag after

  run --separate-stderr compare before after

  [ "$status" -eq 2 ]
  [[ "$stderr" == *"cannot evaluate after"* ]]
}

@test "an unknown ref is an error" {
  host '{"keys": []}' before

  run --separate-stderr compare before nowhere

  [ "$status" -eq 2 ]
  [[ "$stderr" == *"no such commit: nowhere"* ]]
}
