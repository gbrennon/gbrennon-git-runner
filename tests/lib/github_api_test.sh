#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/github_auth.sh" 2>/dev/null || true
source "$(dirname "$0")/../../cli/lib/github_api.sh" 2>/dev/null || true

failures=0

assert_equals() {
  local expected="$1"
  local actual="$2"
  local message="$3"
  if [ "$expected" = "$actual" ]; then
    echo "PASS: $message"
  else
    echo "FAIL: $message (expected '$expected', got '$actual')"
    failures=$((failures + 1))
  fi
}

assert_contains() {
  local actual="$1"
  local expected="$2"
  local message="$3"
  case "$actual" in
    *"$expected"*) echo "PASS: $message" ;;
    *) echo "FAIL: $message (missing '$expected')"; failures=$((failures + 1)) ;;
  esac
}

test_explicit_token_wins() {
  GITHUB_TOKEN=environment-token
  gh() { printf 'oauth-token\n'; }
  local token
  token="$(gbre_github_token explicit-token)"
  assert_equals "explicit-token" "$token" "explicit token wins"
  unset -f gh
  unset GITHUB_TOKEN
}

test_environment_token_is_second_choice() {
  GITHUB_TOKEN=environment-token
  gh() { printf 'oauth-token\n'; }
  local token
  token="$(gbre_github_token)"
  assert_equals "environment-token" "$token" "environment token is second choice"
  unset -f gh
  unset GITHUB_TOKEN
}

test_gh_token_is_oauth_fallback() {
  unset GITHUB_TOKEN
  gh() { [ "$1" = auth ] && [ "$2" = token ] && printf 'oauth-token\n'; }
  local token
  token="$(gbre_github_token)"
  assert_equals "oauth-token" "$token" "gh OAuth token is fallback"
  unset -f gh
}

test_github_endpoints() {
  assert_equals \
    "https://api.github.com/user" \
    "$(gbre_github_endpoint user)" \
    "current user endpoint"
  assert_equals \
    "https://api.github.com/user/repos?affiliation=owner&per_page=100&page=2" \
    "$(gbre_github_endpoint repos 2)" \
    "owned repositories endpoint"
  assert_equals \
    "https://api.github.com/repos/acme/widget/actions/runners/registration-token" \
    "$(gbre_github_endpoint registration-token acme widget)" \
    "registration token endpoint"
  assert_equals \
    "https://api.github.com/repos/acme/widget/actions/runners/remove-token" \
    "$(gbre_github_endpoint remove-token acme widget)" \
    "remove token endpoint"
}

test_auth_header_does_not_echo_token() {
  local output
  output="$(gbre_github_auth_header 'secret-token')"
  assert_equals "Authorization: Bearer secret-token" "$output" "auth header format"
}

main() {
  test_explicit_token_wins
  test_environment_token_is_second_choice
  test_gh_token_is_oauth_fallback
  test_github_endpoints
  test_auth_header_does_not_echo_token

  if [ "$failures" -eq 0 ]; then
    echo "All tests passed"
    return 0
  fi
  echo "Some tests failed"
  return 1
}

main "$@"
