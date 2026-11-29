#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/github_exec.sh" 2>/dev/null || true

mkdir -p .github/workflows
failures=0
assert_contains() {
  case "$1" in
    *"$2"*) echo "PASS: $3" ;;
    *) echo "FAIL: $3 (missing '$2')"; failures=$((failures + 1)) ;;
  esac
}

test_github_list_uses_act() {
  act() { printf '%s\n' "$*"; }
  local output
  output="$(gbre_github_list)"
  assert_contains "$output" "--list" "GitHub list uses act list"
  assert_contains "$output" "--workflows .github/workflows" "GitHub list uses GitHub workflow directory"
  unset -f act
}

test_github_run_uses_podman_and_image() {
  act() { printf '%s\n' "$*"; }
  local output
  output="$(gbre_github_run --dryrun)"
  assert_contains "$output" "--workflows .github/workflows" "GitHub run uses workflow directory"
  assert_contains "$output" "--container-daemon-socket -" "GitHub run disables daemon socket mount"
  assert_contains "$output" "-P ubuntu-latest=" "GitHub run passes image platform mapping"
  assert_contains "$output" "-P self-hosted=" "GitHub run maps self-hosted workflows locally"
  assert_contains "$output" "-P linux=" "GitHub run maps Linux workflows locally"
  assert_contains "$output" "--dryrun" "GitHub run forwards arguments"
  unset -f act
}

test_github_job_requires_id() {
  act() { return 0; }
  if gbre_github_job >/dev/null 2>&1; then
    echo "FAIL: GitHub job requires a job id"
    failures=$((failures + 1))
  else
    echo "PASS: GitHub job requires a job id"
  fi
  unset -f act
}

main() {
  test_github_list_uses_act
  test_github_run_uses_podman_and_image
  test_github_job_requires_id
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
