#!/usr/bin/env bash

gbr_remove_target_cmd() {
  local name="${1:-}"
  if [ -z "$name" ]; then
    echo "gbr remove-target: missing target name" >&2
    return 1
  fi
  if ! gbr_delete_target "$name"; then
    echo "gbr: target '$name' not found" >&2
    return 1
  fi
  echo "gbr: removed target '$name'"
}