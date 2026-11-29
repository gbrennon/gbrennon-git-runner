#!/usr/bin/env bash

gbre_target_field() {
  local content="$1"
  local field="$2"
  printf '%s' "$content" | sed -n "s/^$field: \(.*\)$/\1/p"
}

gbre_print_target_row() {
  local name="$1"
  local content
  content="$(gbre_read_target "$name")"
  printf '%-20s %-32s %-6s %-14s %-14s %s\n' \
    "$name" \
    "$(gbre_target_field "$content" instance)" \
    "$(gbre_target_field "$content" scope)" \
    "$(gbre_target_field "$content" owner)" \
    "$(gbre_target_field "$content" repo)" \
    "$(gbre_target_field "$content" runner_name)"
}

gbre_list_targets_cmd() {
  local names
  names="$(gbre_list_targets)"
  if [ -z "$names" ]; then
    echo "No targets registered. Use 'gbre register' to add one."
    return 0
  fi

  printf '%-20s %-32s %-6s %-14s %-14s %s\n' \
    NAME INSTANCE SCOPE OWNER REPO RUNNER
  local name
  while IFS= read -r name; do
    gbre_print_target_row "$name"
  done <<< "$names"
}