#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/targets.sh"
source "$(dirname "$0")/../../cli/lib/github_auth.sh"
source "$(dirname "$0")/../../cli/lib/github_api.sh"
source "$(dirname "$0")/../../cli/lib/github_register.sh" 2>/dev/null || true

TEST_GBR_HOME="$(mktemp -d)"
export GBR_HOME="$TEST_GBR_HOME"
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
  gbr_github_current_user() { printf '{"login":"alice"}'; }
  gbr_github_owned_repositories() {
    printf '%s\n' '{"owner":{"login":"alice"},"name":"one"}' '{"owner":{"login":"alice"},"name":"two"}'
  }
  gbr_github_request_registration_token() {
    printf 'registration-%s' "$3"
  }

  gbr_github_register_all_repos "account" "runner" "pat" ""

  local first second
  first="$(gbr_read_target account--one)"
  second="$(gbr_read_target account--two)"
  assert_contains "$first" "provider: github" "first target stores GitHub provider"
  assert_contains "$first" "owner: alice" "first target stores owner"
  assert_contains "$first" "repo: one" "first target stores repository"
  assert_contains "$first" "registration_token: registration-one" "first target stores registration token"
  assert_contains "$second" "repo: two" "second target stores repository"
  assert_equals "600" "$(stat -c '%a' "$GBR_HOME/targets/account--one.yaml")" "target is private"

  unset -f gbr_github_current_user gbr_github_owned_repositories gbr_github_request_registration_token
}

test_partial_failure_reports_repository() {
  gbr_github_current_user() { printf '{"login":"alice"}'; }
  gbr_github_owned_repositories() { printf '%s\n' '{"owner":{"login":"alice"},"name":"broken"}'; }
  gbr_github_request_registration_token() { return 1; }
  local output
  output="$(gbr_github_register_all_repos account runner pat '' 2>&1 || true)"
  assert_contains "$output" "broken" "partial failure identifies repository"
  unset -f gbr_github_current_user gbr_github_owned_repositories gbr_github_request_registration_token
}

main() {
  test_registers_each_owned_repository
  test_partial_failure_reports_repository
  rm -rf "$TEST_GBR_HOME"
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
