#!/usr/bin/env bash

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
gbre="$repo_root/cli/gbre"

if [ -z "${TEST_FORGEJO_INSTANCE:-}" ] \
  || [ -z "${TEST_FORGEJO_OWNER:-}" ] \
  || [ -z "${TEST_FORGEJO_REPO:-}" ] \
  || [ -z "${TEST_FORGEJO_PAT:-}" ]; then
  echo "SKIP: set TEST_FORGEJO_INSTANCE, TEST_FORGEJO_OWNER, TEST_FORGEJO_REPO, TEST_FORGEJO_PAT"
  exit 0
fi

TEST_GBR_HOME="$(mktemp -d)"
export GBRE_HOME="$TEST_GBR_HOME"

failures=0

cleanup() {
  "$gbre" remove-target e2e-test >/dev/null 2>&1 || true
  rm -rf "$TEST_GBR_HOME"
}
trap cleanup EXIT

test_register_lists_and_removes() {
  "$gbre" register e2e-test \
    --instance "$TEST_FORGEJO_INSTANCE" \
    --scope repo \
    --owner "$TEST_FORGEJO_OWNER" \
    --repo "$TEST_FORGEJO_REPO" \
    --name e2e-runner \
    --token "$TEST_FORGEJO_PAT" \
    --description "gbre e2e test" >/dev/null

  case "$("$gbre" list-targets)" in
    *e2e-test*) echo "PASS: registered target listed" ;;
    *) echo "FAIL: registered target not listed"; failures=$((failures + 1)) ;;
  esac

  "$gbre" remove-target e2e-test >/dev/null
  case "$("$gbre" list-targets)" in
    *e2e-test*) echo "FAIL: target not removed"; failures=$((failures + 1)) ;;
    *) echo "PASS: target removed" ;;
  esac
}

main() {
  test_register_lists_and_removes

  if [ "$failures" -eq 0 ]; then
    echo "All tests passed"
    return 0
  fi
  echo "Some tests failed"
  return 1
}

main "$@"