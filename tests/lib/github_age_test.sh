#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/github_api.sh"
source "$(dirname "$0")/../../cli/lib/github_register.sh"

failures=0

assert_contains() {
  case "$1" in
    *"$2"*) echo "PASS: $3" ;;
    *) echo "FAIL: $3 (missing '$2')"; failures=$((failures + 1)) ;;
  esac
}

assert_not_contains() {
  case "$1" in
    *"$2"*) echo "FAIL: $3 (found '$2')"; failures=$((failures + 1)) ;;
    *) echo "PASS: $3" ;;
  esac
}

test_owned_repositories_are_limited_to_two_years() {
  GBRE_GITHUB_REPO_CUTOFF_DATE=2024-11-29
  gbre_github_api_get() {
    printf '%s' '[
      {"owner":{"login":"alice"},"name":"old","created_at":"2024-11-28T23:59:59Z"},
      {"owner":{"login":"alice"},"name":"recent","created_at":"2024-11-29T00:00:00Z"},
      {"owner":{"login":"alice"},"name":"new","created_at":"2025-06-01T00:00:00Z"}
    ]'
  }

  local repositories
  repositories="$(gbre_github_owned_repositories pat)"
  assert_not_contains "$repositories" '"name":"old"' "repositories older than cutoff are excluded"
  assert_contains "$repositories" '"name":"recent"' "repository on cutoff is included"
  assert_contains "$repositories" '"name":"new"' "new repository is included"
  unset -f gbre_github_api_get
  unset GBRE_GITHUB_REPO_CUTOFF_DATE
}

test_default_max_age_is_two_years() {
  unset GBRE_GITHUB_REPO_MAX_AGE_YEARS
  local years
  years="$(gbre_github_repo_max_age_years)"
  if [ "$years" = "2" ]; then echo "PASS: default repository age is two years"; else echo "FAIL: default repository age is two years"; failures=$((failures + 1)); fi
}

test_zero_disables_age_filter() {
  GBRE_GITHUB_REPO_MAX_AGE_YEARS=0
  if gbre_github_repo_is_recent 2000-01-01T00:00:00Z; then echo "PASS: zero disables repository age filter"; else echo "FAIL: zero disables repository age filter"; failures=$((failures + 1)); fi
  unset GBRE_GITHUB_REPO_MAX_AGE_YEARS
}

main() {
  test_owned_repositories_are_limited_to_two_years
  test_default_max_age_is_two_years
  test_zero_disables_age_filter
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
