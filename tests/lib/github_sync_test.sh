#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/targets.sh"
source "$(dirname "$0")/../../cli/lib/list_targets.sh"
source "$(dirname "$0")/../../cli/lib/github_register.sh"
source "$(dirname "$0")/../../cli/lib/github_daemon.sh"

TEST_GBR_HOME="$(mktemp -d)"
export GBRE_HOME="$TEST_GBR_HOME"
failures=0

assert_contains() {
  case "$1" in
    *"$2"*) echo "PASS: $3" ;;
    *) echo "FAIL: $3 (missing '$2')"; failures=$((failures + 1)) ;;
  esac
}

test_sync_registers_only_new_repository() {
  gbre_write_target account--existing $'name: account--existing\nprovider: github\nowner: alice\nrepo: existing\nrunner_name: machine\naccess_token: pat\nlabels: self-hosted,linux\n'
  gbre_github_owned_repositories() {
    printf '%s\n' \
      '{"owner":"alice","name":"existing"}' \
      '{"owner":"alice","name":"new-repository"}'
  }
  gbre_github_request_registration_token() { printf 'registration-new'; }

  gbre_github_sync_group account machine pat 'self-hosted,linux'

  local names
  names="$(gbre_github_target_names)"
  assert_contains "$names" "account--existing" "existing repository remains registered"
  assert_contains "$names" "account--new-repository" "new repository is registered"
  unset -f gbre_github_owned_repositories gbre_github_request_registration_token
}

test_sync_interval_defaults_to_hour() {
  unset GBRE_GITHUB_SYNC_INTERVAL
  assert_contains "$(gbre_github_sync_interval)" "1h" "GitHub sync defaults to hourly"
}

test_sync_can_be_disabled() {
  GBRE_GITHUB_SYNC_INTERVAL=0
  case "$(gbre_github_sync_interval)" in
    0) echo "PASS: GitHub sync can be disabled" ;;
    *) echo "FAIL: GitHub sync can be disabled"; failures=$((failures + 1)) ;;
  esac
  unset GBRE_GITHUB_SYNC_INTERVAL
}

main() {
  test_sync_registers_only_new_repository
  test_sync_interval_defaults_to_hour
  test_sync_can_be_disabled
  rm -rf "$TEST_GBR_HOME"
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
