#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/targets.sh"
source "$(dirname "$0")/../../cli/lib/list_targets.sh"
source "$(dirname "$0")/../../cli/lib/github_daemon.sh" 2>/dev/null || true

TEST_FJR_HOME="$(mktemp -d)"
export FJR_HOME="$TEST_FJR_HOME"
failures=0

assert_contains() {
  case "$1" in
    *"$2"*) echo "PASS: $3" ;;
    *) echo "FAIL: $3 (missing '$2')"; failures=$((failures + 1)) ;;
  esac
}

test_github_target_detection() {
  fjr_write_target github--one $'name: github--one\nprovider: github\nowner: alice\nrepo: one\n'
  fjr_write_target forgejo $'name: forgejo\nprovider: forgejo\ninstance: https://codeberg.org\n'
  local names
  names="$(fjr_github_target_names)"
  assert_contains "$names" "github--one" "GitHub target is detected"
  case "$names" in *forgejo*) echo "FAIL: Forgejo target leaked into GitHub list"; failures=$((failures + 1));; *) echo "PASS: Forgejo target excluded from GitHub list";; esac
}

test_start_runner_uses_isolated_directory() {
  local captured
  fjr_github_prepare_runner() { printf 'prepared:%s\n' "$1"; }
  fjr_github_runner_process() { printf 'process:%s:%s\n' "$1" "$2"; }
  captured="$(fjr_github_start_runner github--one)"
  assert_contains "$captured" "prepared:github--one" "runner is prepared per target"
  assert_contains "$captured" "process:github--one" "runner process is started per target"
  unset -f fjr_github_prepare_runner fjr_github_runner_process
}

main() {
  test_github_target_detection
  test_start_runner_uses_isolated_directory
  rm -rf "$TEST_FJR_HOME"
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
