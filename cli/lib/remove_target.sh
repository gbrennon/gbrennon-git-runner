#!/usr/bin/env bash

gbre_remove_target_cmd() {
  local name="${1:-}"
  if [ -z "$name" ]; then
    echo "gbre remove-target: missing target name" >&2
    return 1
  fi
  if ! gbre_delete_target "$name"; then
    echo "gbre: target '$name' not found" >&2
    return 1
  fi
  echo "gbre: removed target '$name'"
}