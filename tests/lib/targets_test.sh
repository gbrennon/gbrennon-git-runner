#!/usr/bin/env bash
# Tests for target registry utilities

# Source the libraries
source "$(dirname "$0")/../../cli/lib/common.sh"
source "$(dirname "$0")/../../cli/lib/targets.sh"

# Test setup/teardown
TEST_GBR_HOME="$(mktemp -d)"
export GBRE_HOME="$TEST_GBR_HOME"

teardown() {
  rm -rf "$TEST_GBR_HOME"
}

# Test gbre_targets_dir creates directory
test_gbr_targets_dir_creates_dir() {
  local dir
  dir="$(gbre_targets_dir)"
  [ -d "$dir" ] || { echo "FAIL: directory not created"; return 1; }
  [ "$dir" = "$TEST_GBR_HOME/targets" ] || { echo "FAIL: wrong path: $dir"; return 1; }
  echo "PASS: gbre_targets_dir creates directory"
}

# Test gbre_target_file returns correct path
test_gbr_target_file_returns_path() {
  local file
  file="$(gbre_target_file "my-target")"
  [ "$file" = "$TEST_GBR_HOME/targets/my-target.yaml" ] || { echo "FAIL: wrong path: $file"; return 1; }
  echo "PASS: gbre_target_file returns correct path"
}

# Test gbre_target_file fails without name
test_gbr_target_file_fails_without_name() {
  gbre_target_file "" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_target_file fails without name"
}

# Test gbre_write_target writes config
test_gbr_write_target_writes_config() {
  local config="instance: https://example.com
token: secret123"
  gbre_write_target "test-target" "$config" || { echo "FAIL: write failed"; return 1; }
  local file
  file="$(gbre_target_file "test-target")"
  [ -f "$file" ] || { echo "FAIL: file not created"; return 1; }
  local content
  content="$(cat "$file")"
  [ "$content" = "$config" ] || { echo "FAIL: content mismatch"; return 1; }
  echo "PASS: gbre_write_target writes config"
}

# Test gbre_write_target fails without name
test_gbr_write_target_fails_without_name() {
  gbre_write_target "" "config" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_write_target fails without name"
}

# Test gbre_write_target fails without config
test_gbr_write_target_fails_without_config() {
  gbre_write_target "name" "" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_write_target fails without config"
}

# Test gbre_read_target reads config
test_gbr_read_target_reads_config() {
  local config="instance: https://example.com
token: secret123"
  gbre_write_target "read-target" "$config"
  local read_config
  read_config="$(gbre_read_target "read-target")"
  [ "$read_config" = "$config" ] || { echo "FAIL: content mismatch"; return 1; }
  echo "PASS: gbre_read_target reads config"
}

# Test gbre_read_target fails for non-existent target
test_gbr_read_target_fails_for_missing() {
  gbre_read_target "nonexistent" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_read_target fails for non-existent target"
}

# Test gbre_read_target fails without name
test_gbr_read_target_fails_without_name() {
  gbre_read_target "" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_read_target fails without name"
}

# Test gbre_delete_target deletes target
test_gbr_delete_target_deletes() {
  gbre_write_target "delete-target" "config"
  gbre_delete_target "delete-target" || { echo "FAIL: delete failed"; return 1; }
  local file
  file="$(gbre_target_file "delete-target")"
  [ ! -f "$file" ] || { echo "FAIL: file still exists"; return 1; }
  echo "PASS: gbre_delete_target deletes target"
}

# Test gbre_delete_target fails for non-existent target
test_gbr_delete_target_fails_for_missing() {
  gbre_delete_target "nonexistent" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_delete_target fails for non-existent target"
}

# Test gbre_delete_target fails without name
test_gbr_delete_target_fails_without_name() {
  gbre_delete_target "" 2>/dev/null && { echo "FAIL: should have failed"; return 1; }
  echo "PASS: gbre_delete_target fails without name"
}

# Test gbre_list_targets empty - runs first with clean state
test_gbr_list_targets_empty() {
  local list
  list="$(gbre_list_targets)"
  [ -z "$list" ] || { echo "FAIL: should be empty"; return 1; }
  echo "PASS: gbre_list_targets empty"
}

# Test gbre_list_targets lists targets
test_gbr_list_targets_lists() {
  gbre_write_target "target-a" "config-a"
  gbre_write_target "target-b" "config-b"
  gbre_write_target "target-c" "config-c"
  local list
  list="$(gbre_list_targets)"
  [ "$(echo "$list" | grep -c '^target-a$')" -eq 1 ] || { echo "FAIL: target-a missing"; return 1; }
  [ "$(echo "$list" | grep -c '^target-b$')" -eq 1 ] || { echo "FAIL: target-b missing"; return 1; }
  [ "$(echo "$list" | grep -c '^target-c$')" -eq 1 ] || { echo "FAIL: target-c missing"; return 1; }
  echo "PASS: gbre_list_targets lists targets"
}

# Run all tests
main() {
  local failed=0
  test_gbr_list_targets_empty || failed=1
  test_gbr_targets_dir_creates_dir || failed=1
  test_gbr_target_file_returns_path || failed=1
  test_gbr_target_file_fails_without_name || failed=1
  test_gbr_write_target_writes_config || failed=1
  test_gbr_write_target_fails_without_name || failed=1
  test_gbr_write_target_fails_without_config || failed=1
  test_gbr_read_target_reads_config || failed=1
  test_gbr_read_target_fails_for_missing || failed=1
  test_gbr_read_target_fails_without_name || failed=1
  test_gbr_delete_target_deletes || failed=1
  test_gbr_delete_target_fails_for_missing || failed=1
  test_gbr_delete_target_fails_without_name || failed=1
  test_gbr_list_targets_lists || failed=1
  teardown
  if [ "$failed" -eq 0 ]; then
    echo "All tests passed"
    exit 0
  else
    echo "Some tests failed"
    exit 1
  fi
}

main "$@"