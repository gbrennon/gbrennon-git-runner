#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/targets.sh"
source "$(dirname "$0")/../../cli/lib/github_auth.sh"
source "$(dirname "$0")/../../cli/lib/github_api.sh"
source "$(dirname "$0")/../../cli/lib/github_register.sh" 2>/dev/null || true

TEST_FJR_HOME="$(mktemp -d)"
export FJR_HOME="$TEST_FJR_HOME"
failures=0

assert_contains() {
  case "$1" in
    *"$2"*) echo "PASS: $3" ;;
    *) echo "FAIL: $3 (missing '$2')"; failures=$((failures + 1)) ;;
  esac
}

assert_equals() {
  if [ "$1" = "$2" ]; then echo "PASS: $3"; else echo "FAIL: $3 (expected '$1', got '$2')"; failures=$((failures + 1)); fi
}

test_registers_each_owned_repository() {
  fjr_github_current_user() { printf '{"login":"alice"}'; }
  fjr_github_owned_repositories() {
    printf '%s\n' '{"owner":{"login":"alice"},"name":"one"}' '{"owner":{"login":"alice"},"name":"two"}'
  }
  fjr_github_request_registration_token() {
    printf 'registration-%s' "$3"
  }

  fjr_github_register_all_repos "account" "runner" "pat" ""

  local first second
  first="$(fjr_read_target account--one)"
  second="$(fjr_read_target account--two)"
  assert_contains "$first" "provider: github" "first target stores GitHub provider"
  assert_contains "$first" "owner: alice" "first target stores owner"
  assert_contains "$first" "repo: one" "first target stores repository"
  assert_contains "$first" "registration_token: registration-one" "first target stores registration token"
  assert_contains "$second" "repo: two" "second target stores repository"
  assert_equals "600" "$(stat -c '%a' "$FJR_HOME/targets/account--one.yaml")" "target is private"

  unset -f fjr_github_current_user fjr_github_owned_repositories fjr_github_request_registration_token
}

test_partial_failure_reports_repository() {
  fjr_github_current_user() { printf '{"login":"alice"}'; }
  fjr_github_owned_repositories() { printf '%s\n' '{"owner":{"login":"alice"},"name":"broken"}'; }
  fjr_github_request_registration_token() { return 1; }
  local output
  output="$(fjr_github_register_all_repos account runner pat '' 2>&1 || true)"
  assert_contains "$output" "broken" "partial failure identifies repository"
  unset -f fjr_github_current_user fjr_github_owned_repositories fjr_github_request_registration_token
}

main() {
  test_registers_each_owned_repository
  test_partial_failure_reports_repository
  rm -rf "$TEST_FJR_HOME"
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
