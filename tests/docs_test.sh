#!/usr/bin/env bash

repo_root="$(cd "$(dirname "$0")/.." && pwd)"

failures=0

assert_file_contains() {
  if grep -q -- "$2" "$repo_root/$1"; then
    echo "PASS: $3"
  else
    echo "FAIL: $3"
    failures=$((failures + 1))
  fi
}

assert_file_exists() {
  if [ -f "$repo_root/$1" ]; then
    echo "PASS: $2"
  else
    echo "FAIL: $2"
    failures=$((failures + 1))
  fi
}

assert_file_absent() {
  if [ -f "$repo_root/$1" ]; then
    echo "FAIL: $2"
    failures=$((failures + 1))
  else
    echo "PASS: $2"
  fi
}

main() {
  assert_file_contains README.md 'gbre register' "README documents register"
  assert_file_contains README.md 'gbre daemon' "README documents daemon"
  assert_file_contains README.md 'registering-on-forgejo.md' "README links generic guide"
  assert_file_exists docs/registering-on-forgejo.md "generic guide exists"
  assert_file_absent docs/registering-on-codeberg.md "codeberg-only guide removed"
  assert_file_contains docs/using-codeberg-runner.md 'gbre register' "usage guide uses register"
  assert_file_contains README.md 'gbre github run' "README documents GitHub workflow execution"
  assert_file_contains README.md 'register-all-repos github' "README documents GitHub registration"
  assert_file_contains README.md 'cli-reference.md' "README links CLI reference"
  assert_file_exists docs/cli-reference.md "CLI reference exists"
  assert_file_contains docs/cli-reference.md 'GBRE_GITHUB_REPO_MAX_AGE_YEARS' "CLI reference documents GitHub age filter"
  assert_file_contains docs/cli-reference.md '--dry-run' "CLI reference documents gc dry run"
  assert_file_exists docs/registering-on-github.md "GitHub registration guide exists"
  assert_file_contains docs/registering-on-github.md 'GBRE_GITHUB_SYNC_INTERVAL' "GitHub guide documents repository sync"
  assert_file_contains docs/registering-on-github.md 'GBRE_GITHUB_REPO_MAX_AGE_YEARS' "GitHub guide documents repository age filter"
  assert_file_contains docs/registering-on-github.md '~/.config/gbre' "GitHub guide documents the target directory"

  if [ "$failures" -eq 0 ]; then
    echo "All tests passed"
    return 0
  fi
  echo "Some tests failed"
  return 1
}

main "$@"