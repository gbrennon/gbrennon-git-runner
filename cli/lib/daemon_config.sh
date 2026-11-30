#!/usr/bin/env bash

gbre_daemon_config_header() {
  cat <<'YAML'
log:
  level: info

runner:
  file: .runner
  capacity: 1
  timeout: 3h

cache:
  enabled: true

container:
  network: host
  docker_host: "-"
  valid_volumes: []

server:
  connections:
YAML
}

gbre_emit_labels() {
  local labels_csv="$1"
  local label
  local IFS=','
  for label in $labels_csv; do
    [ -n "$label" ] || continue
    printf '        - "%s"\n' "$label"
  done
}

gbre_emit_connection() {
  local name="$1"
  local content
  content="$(gbre_read_target "$name")"

  local instance uuid token labels
  instance="$(gbre_target_field "$content" instance)"
  uuid="$(gbre_target_field "$content" uuid)"
  token="$(gbre_target_field "$content" token)"
  labels="$(gbre_target_field "$content" labels)"

  printf '    %s:\n' "$name"
  printf '      url: %s/\n' "${instance%/}"
  printf '      uuid: %s\n' "$uuid"
  printf '      token: %s\n' "$token"
  printf '      labels:\n'
  gbre_emit_labels "$labels"
}

gbre_forgejo_target_names() {
  local name content provider
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    content="$(gbre_read_target "$name")"
    provider="$(gbre_target_field "$content" provider)"
    [ "$provider" != "github" ] && printf '%s\n' "$name"
  done < <(gbre_list_targets)
  return 0
}

gbre_generate_daemon_config() {
  local names
  names="$(gbre_forgejo_target_names)"
  if [ -z "$names" ]; then
    echo "gbre: no Forgejo targets registered. Run 'gbre register' first." >&2
    return 1
  fi

  gbre_daemon_config_header
  local name
  while IFS= read -r name; do
    gbre_emit_connection "$name"
  done <<< "$names"
}