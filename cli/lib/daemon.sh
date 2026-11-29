#!/usr/bin/env bash

# Run one runner daemon process for all registered targets, with an optional
# in-process garbage-collection loop so disk cleanup survives even when the
# hourly systemd timer is missing or broken. GBRE_GC_INTERVAL controls it
# (Go duration for `sleep`, e.g. 1h; 0/off disables the loop). The loop calls
# `gbre gc`, which never touches running containers or the images they use.
gbre_daemon() {
  local gc_interval gc_pid="" github_pid="" config_file="" forgejo_names github_names
  gc_interval="$(gbre_gc_interval)"
  forgejo_names="$(gbre_forgejo_target_names)"
  github_names="$(gbre_github_target_names)"
  if [ -z "$forgejo_names" ] && [ -z "$github_names" ]; then
    echo "gbre: no targets registered. Run 'gbre register' first." >&2
    return 1
  fi

  if gbre_gc_enabled "$gc_interval"; then
    (
      trap - RETURN
      while sleep "$gc_interval"; do
        gbre_gc >>"${GBRE_GC_LOG:-/dev/null}" 2>&1 || true
      done
    ) &
    gc_pid="$!"
  fi

  if [ -n "$github_names" ]; then
    gbre_github_daemon "$@" &
    github_pid="$!"
  fi

  local status=0
  if [ -n "$forgejo_names" ]; then
    gbre_require_forgejo_runner
    config_file="$(mktemp --suffix=.yaml)"
    gbre_generate_daemon_config > "$config_file" || status=1
    if [ "$status" -eq 0 ]; then
      DOCKER_HOST="$(gbre_podman_socket)" forgejo-runner daemon \
        --config "$config_file" "$@" || status=$?
    fi
  elif [ -n "$github_pid" ]; then
    wait "$github_pid" || status=$?
  fi

  [ -n "$github_pid" ] && kill "$github_pid" 2>/dev/null || true
  [ -n "$gc_pid" ] && kill "$gc_pid" 2>/dev/null || true
  [ -n "$config_file" ] && rm -f "$config_file"
  return "$status"
}
