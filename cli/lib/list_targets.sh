#!/usr/bin/env bash

gbr_target_field() {
  local content="$1"
  local field="$2"
  printf '%s' "$content" | sed -n "s/^$field: \(.*\)$/\1/p"
}

gbr_print_target_row() {
  local name="$1"
  local content
  content="$(gbr_read_target "$name")"
  printf '%-20s %-32s %-6s %-14s %-14s %s\n' \
    "$name" \
    "$(gbr_target_field "$content" instance)" \
    "$(gbr_target_field "$content" scope)" \
    "$(gbr_target_field "$content" owner)" \
    "$(gbr_target_field "$content" repo)" \
    "$(gbr_target_field "$content" runner_name)"
}

gbr_list_targets_cmd() {
  local names
  names="$(gbr_list_targets)"
  if [ -z "$names" ]; then
    echo "No targets registered. Use 'gbr register' to add one."
    return 0
  fi

  printf '%-20s %-32s %-6s %-14s %-14s %s\n' \
    NAME INSTANCE SCOPE OWNER REPO RUNNER
  local name
  while IFS= read -r name; do
    gbr_print_target_row "$name"
  done <<< "$names"
}