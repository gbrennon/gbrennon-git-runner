#!/usr/bin/env bash

source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/targets.sh"
source "$(dirname "$0")/../../cli/lib/list_targets.sh"
source "$(dirname "$0")/../../cli/lib/github_daemon.sh" 2>/dev/null || true

TEST_GBR_HOME="$(mktemp -d)"
export GBRE_HOME="$TEST_GBR_HOME"
failures=0

assert_contains() {
  case "$1" in
    *"$2"*) echo "PASS: $3" ;;
    *) echo "FAIL: $3 (missing '$2')"; failures=$((failures + 1)) ;;
  esac
}

test_versioned_runner_asset_is_selected() {
  local release_json asset_url
  release_json='{"assets":[{"name":"actions-runner-linux-x64-2.338.2.tar.gz","browser_download_url":"https://example.test/runner.tar.gz"}]}'
  asset_url="$(gbre_github_runner_asset_url x64 "$release_json")"
  assert_contains "$asset_url" "https://example.test/runner.tar.gz" \
    "versioned GitHub runner asset is selected"
}

test_github_target_detection() {
  gbre_write_target github--one $'name: github--one\nprovider: github\nowner: alice\nrepo: one\n'
  gbre_write_target forgejo $'name: forgejo\nprovider: forgejo\ninstance: https://codeberg.org\n'
  local names
  names="$(gbre_github_target_names)"
  assert_contains "$names" "github--one" "GitHub target is detected"
  case "$names" in *forgejo*) echo "FAIL: Forgejo target leaked into GitHub list"; failures=$((failures + 1));; *) echo "PASS: Forgejo target excluded from GitHub list";; esac
}

test_runner_process_uses_isolated_git_config() {
  local runner_dir
  runner_dir="$(gbre_github_runner_dir github--one)"
  mkdir -p "$runner_dir"
  cat > "$runner_dir/run.sh" <<'RUNNER'
#!/usr/bin/env bash
printf '%s' "${GIT_CONFIG_GLOBAL:-unset}" > "$PWD/git-config-global"
RUNNER
  chmod +x "$runner_dir/run.sh"
  gbre_github_runner_process github--one
  assert_contains "$(cat "$runner_dir/git-config-global")" "/dev/null" \
    "runner process ignores host Git config rewrites"
}

test_start_runner_uses_isolated_directory() {
  local captured
  gbre_github_prepare_runner() { printf 'prepared:%s\n' "$1"; }
  gbre_github_runner_process() { printf 'process:%s:%s\n' "$1" "$2"; }
  captured="$(gbre_github_start_runner github--one)"
  assert_contains "$captured" "prepared:github--one" "runner is prepared per target"
  assert_contains "$captured" "process:github--one" "runner process is started per target"
  unset -f gbre_github_prepare_runner gbre_github_runner_process
}

main() {
  test_versioned_runner_asset_is_selected
  test_github_target_detection
  test_runner_process_uses_isolated_git_config
  test_start_runner_uses_isolated_directory
  rm -rf "$TEST_GBR_HOME"
  if [ "$failures" -eq 0 ]; then echo "All tests passed"; return 0; fi
  echo "Some tests failed"; return 1
}
main "$@"
